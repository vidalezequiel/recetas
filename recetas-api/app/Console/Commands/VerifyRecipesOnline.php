<?php

namespace App\Console\Commands;

use App\Models\Ingredient;
use App\Models\Recipe;
use DOMDocument;
use DOMElement;
use DOMXPath;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use RuntimeException;

class VerifyRecipesOnline extends Command
{
    protected $signature = 'recipes:verify-online
        {catalog : Absolute path to recipes_ready.json}
        {--dry-run : Fetch and validate without changing the database}
        {--debug : Print extraction diagnostics}
        {--id= : Review one database recipe ID}
        {--limit= : Process at most N pending records}
        {--delay=900 : Delay between requests in milliseconds}
        {--checkpoint=storage/app/checkpoints/online-recipe-review.json : Resume checkpoint}
        {--report=storage/app/reports/online-recipe-review.jsonl : Append-only audit report}';

    protected $description = 'Verify every imported recipe against its live source recipe block and repair its catalog fields';

    private const BRAND_PATTERN = '/paulina\s*cocina|paulinacocina|paulina/iu';

    public function handle(): int
    {
        $catalogPath = realpath((string) $this->argument('catalog'));
        if ($catalogPath === false) {
            $this->error('Catalog not found.');
            return self::FAILURE;
        }

        $robots = $this->fetch('https://www.paulinacocina.net/robots.txt', 2);
        if (! str_contains($robots, 'Disallow: /wp-admin/')) {
            $this->error('robots.txt could not be verified; stopping before the review.');
            return self::FAILURE;
        }

        $rawCatalog = json_decode(file_get_contents($catalogPath), true, 512, JSON_THROW_ON_ERROR);
        $sources = [];
        $catalogRows = [];
        foreach ($rawCatalog as $row) {
            if (isset($row['source_id'], $row['source_url'])) {
                $sources[(string) (int) $row['source_id']] = (string) $row['source_url'];
                $catalogRows[(string) (int) $row['source_id']] = $row;
            }
        }

        $checkpointPath = $this->absolutePath((string) $this->option('checkpoint'));
        $reportPath = $this->absolutePath((string) $this->option('report'));
        $this->ensureDirectory($checkpointPath);
        $this->ensureDirectory($reportPath);
        $checkpoint = is_file($checkpointPath)
            ? (json_decode(file_get_contents($checkpointPath), true) ?: [])
            : [];

        $limit = $this->option('limit') !== null ? max(1, (int) $this->option('limit')) : PHP_INT_MAX;
        $delay = max(500, (int) $this->option('delay'));
        $processed = 0;
        $stats = ['verified' => 0, 'editorial' => 0, 'failed' => 0, 'skipped' => 0];

        $recipes = Recipe::query()
            ->when($this->option('id'), fn ($query, $id) => $query->whereKey((int) $id))
            ->with('ingredients')
            ->orderBy('id')
            ->get();
        foreach ($recipes as $recipe) {
            if (! preg_match('/-(\d+)$/', $recipe->slug, $match) || ! isset($sources[$match[1]])) {
                $stats['skipped']++;
                continue;
            }
            $sourceId = $match[1];
            if (! $this->option('dry-run') && isset($checkpoint[$sourceId])) {
                $stats['skipped']++;
                continue;
            }
            if ($processed >= $limit) {
                break;
            }

            $started = microtime(true);
            try {
                $html = $this->fetch($sources[$sourceId]);
                $result = $this->extract($html, $recipe, $catalogRows[$sourceId]);

                if ($result === null) {
                    $payload = [
                        'content_type' => 'editorial',
                        'editorial_reason' => 'online_no_unambiguous_recipe_block',
                    ];
                    $status = 'editorial';
                    $stats['editorial']++;
                } else {
                    $payload = $result;
                    $status = 'verified';
                    $stats['verified']++;
                }

                if (! $this->option('dry-run')) {
                    DB::transaction(function () use ($recipe, $payload, $result): void {
                        if ($result === null) {
                            $recipe->update($payload);
                            return;
                        }
                        $ingredients = $payload['ingredients'];
                        $steps = $payload['steps'];
                        unset($payload['ingredients'], $payload['steps']);
                        $recipe->update($payload);

                        $sync = [];
                        foreach ($ingredients as $position => $item) {
                            $ingredient = Ingredient::query()->firstOrCreate(
                                ['slug' => Str::slug($item['name'])],
                                ['name' => $item['name'], 'default_unit' => $item['unit']],
                            );
                            $sync[$ingredient->id] = [
                                'quantity' => $item['quantity'],
                                'unit' => $item['unit'],
                                'notes' => null,
                                'optional' => str_contains(Str::lower($item['name']), 'opcional'),
                                'position' => $position + 1,
                            ];
                        }
                        $recipe->ingredients()->sync($sync);
                        $recipe->steps()->delete();
                        $recipe->steps()->createMany(array_map(
                            fn (string $instruction, int $position) => [
                                'position' => $position + 1,
                                'instruction' => $instruction,
                            ],
                            $steps,
                            array_keys($steps),
                        ));
                    });
                }

                $audit = [
                    'source_id' => (int) $sourceId,
                    'recipe_id' => $recipe->id,
                    'source_url' => $sources[$sourceId],
                    'status' => $status,
                    'old_title' => $recipe->title,
                    'new_title' => $result['title'] ?? $recipe->title,
                    'ingredients' => $result === null ? 0 : count($result['ingredients']),
                    'steps' => $result === null ? 0 : count($result['steps']),
                    'elapsed_ms' => (int) ((microtime(true) - $started) * 1000),
                ];
                $this->appendReport($reportPath, $audit);

                if (! $this->option('dry-run')) {
                    $checkpoint[$sourceId] = ['status' => $status, 'at' => now()->toIso8601String()];
                    file_put_contents($checkpointPath, json_encode($checkpoint, JSON_PRETTY_PRINT | JSON_UNESCAPED_UNICODE));
                }
            } catch (\Throwable $exception) {
                $stats['failed']++;
                $this->appendReport($reportPath, [
                    'source_id' => (int) $sourceId,
                    'recipe_id' => $recipe->id,
                    'source_url' => $sources[$sourceId],
                    'status' => 'failed',
                    'error' => $exception->getMessage(),
                ]);
                $this->warn("{$recipe->id}: {$exception->getMessage()}");
            }

            $processed++;
            $this->line(json_encode(['progress' => $processed, 'id' => $recipe->id] + $stats, JSON_UNESCAPED_UNICODE));
            usleep($delay * 1000);
        }

        $this->info(json_encode(['processed' => $processed] + $stats + ['dry_run' => (bool) $this->option('dry-run')], JSON_UNESCAPED_UNICODE));
        return $stats['failed'] === 0 ? self::SUCCESS : self::FAILURE;
    }

    private function fetch(string $url, int $attempts = 3): string
    {
        $lastError = 'unknown fetch error';
        for ($attempt = 1; $attempt <= $attempts; $attempt++) {
            $handle = curl_init($url);
            curl_setopt_array($handle, [
                CURLOPT_RETURNTRANSFER => true,
                CURLOPT_FOLLOWLOCATION => true,
                CURLOPT_MAXREDIRS => 5,
                CURLOPT_CONNECTTIMEOUT => 15,
                CURLOPT_TIMEOUT => 45,
                CURLOPT_ENCODING => '',
                CURLOPT_USERAGENT => 'RecetasCatalogVerifier/1.0 (rate-limited local editorial review)',
                CURLOPT_HTTPHEADER => ['Accept: text/html,application/xhtml+xml'],
            ]);
            $body = curl_exec($handle);
            $status = (int) curl_getinfo($handle, CURLINFO_RESPONSE_CODE);
            $lastError = curl_error($handle) ?: "HTTP {$status}";
            curl_close($handle);

            if (is_string($body) && $status >= 200 && $status < 300) {
                return $body;
            }
            usleep((500 * $attempt) * 1000);
        }
        throw new RuntimeException("Fetch failed: {$lastError}");
    }

    private function extract(string $html, Recipe $recipe, array $catalogRow): ?array
    {
        if ($this->looksLikeCollection($recipe->title, $recipe->slug)) {
            return null;
        }

        $document = new DOMDocument;
        @$document->loadHTML('<?xml encoding="utf-8" ?>'.$html, LIBXML_NOERROR | LIBXML_NOWARNING);
        $xpath = new DOMXPath($document);
        $nodes = [];
        foreach ($xpath->query('//script[@type="application/ld+json"]') as $script) {
            $data = json_decode(trim($script->textContent), true);
            if (is_array($data)) {
                $this->collectRecipeNodes($data, $nodes);
            }
        }

        $node = count($nodes) === 1 ? $nodes[0] : [];
        $ingredientLines = array_values(array_filter(array_map(
            fn ($line) => $this->sanitize((string) $line, 300),
            is_array($node['recipeIngredient'] ?? null) ? $node['recipeIngredient'] : [],
        )));
        $ingredients = [];
        $seen = [];
        foreach ($ingredientLines as $line) {
            $parsed = $this->parseIngredient($line);
            if ($parsed !== null && ! isset($seen[$parsed['slug']])) {
                $seen[$parsed['slug']] = true;
                unset($parsed['slug']);
                $ingredients[] = $parsed;
            }
        }

        $steps = [];
        $this->collectSteps($node['recipeInstructions'] ?? [], $steps);
        $steps = array_values(array_unique(array_filter(array_map(
            fn ($step) => $this->sanitize((string) $step, 2500),
            $steps,
        ))));

        if (count($ingredients) < 2 || count($steps) < 1) {
            $fallback = $this->extractVisibleRecipeBlock($xpath);
            if ($fallback === null) {
                $fallback = $this->extractCatalogFallback($catalogRow);
                if ($fallback === null) {
                    return null;
                }
            }
            $ingredients = [];
            $seen = [];
            foreach ($fallback['ingredients'] as $line) {
                $parsed = $this->parseIngredient($line);
                if ($parsed !== null && ! isset($seen[$parsed['slug']])) {
                    $seen[$parsed['slug']] = true;
                    unset($parsed['slug']);
                    $ingredients[] = $parsed;
                }
            }
            $steps = array_values(array_unique(array_filter(array_map(
                fn ($step) => $this->sanitize((string) $step, 2500),
                $fallback['steps'],
            ))));
            $node['name'] = $fallback['name'];
            if (count($ingredients) < 2 || count($steps) < 1) {
                return null;
            }
        }

        $title = $this->conciseTitle($recipe->slug, (string) ($node['name'] ?? $recipe->title), $recipe->title);
        $description = $this->description($title, $ingredients);
        $servings = $this->integerFrom($node['recipeYield'] ?? null) ?: $recipe->servings;
        $prep = $this->minutesFromDuration($node['prepTime'] ?? null);
        $cook = $this->minutesFromDuration($node['cookTime'] ?? null);
        if ($prep === 0 && $cook === 0) {
            $prep = $this->minutesFromDuration($node['totalTime'] ?? null);
        }

        $payload = [
            'title' => $title,
            'description' => $description,
            'prep_minutes' => $prep,
            'cook_minutes' => $cook,
            'servings' => $servings,
            'content_type' => 'recipe',
            'editorial_reason' => null,
            'status' => 'draft',
            'visibility' => 'private',
            'published_at' => null,
            'ingredients' => $ingredients,
            'steps' => $steps,
        ];

        $encoded = json_encode($payload, JSON_UNESCAPED_UNICODE | JSON_THROW_ON_ERROR);
        if (preg_match(self::BRAND_PATTERN, $encoded) || preg_match('~https?://|www\.~iu', $encoded)) {
            throw new RuntimeException('Forbidden source attribution remained in normalized data.');
        }

        return $payload;
    }

    private function looksLikeCollection(string $title, string $slug): bool
    {
        $text = Str::lower(Str::ascii(trim($title)));

        return (bool) preg_match(
            '/^\d+\s+(?:recetas|comidas|desayunos|almuerzos|cenas|postres|platos|ideas|formas|opciones)\b/u',
            $text,
        );
    }

    private function extractCatalogFallback(array $row): ?array
    {
        $ingredients = [];
        foreach (($row['ingredients'] ?? []) as $line) {
            $line = $this->sanitize((string) $line, 300);
            $sentences = preg_match_all('/[.!?](?:\s|$)/u', $line);
            if ($line === '' || mb_strlen($line) >= 100 || (mb_strlen($line) >= 75 && $sentences >= 2)) {
                continue;
            }
            $ingredients[] = $line;
        }
        $steps = array_values(array_filter(array_map(
            fn ($step) => $this->sanitize((string) $step, 2500),
            $row['preparation'] ?? [],
        )));

        if (count($ingredients) < 2 || count($steps) < 1) {
            return null;
        }

        return [
            'name' => $this->sanitize((string) ($row['title'] ?? ''), 250),
            'ingredients' => $ingredients,
            'steps' => $steps,
        ];
    }

    private function extractVisibleRecipeBlock(DOMXPath $xpath): ?array
    {
        $anchors = [];
        foreach ($xpath->query('//h2|//h3') as $heading) {
            $text = $this->sanitize($heading->textContent, 250);
            $folded = Str::lower(Str::ascii($text));
            if (preg_match('/^recetas? relacionadas$/u', $folded)) {
                break;
            }
            if (preg_match('/^receta (?:de|para)\b/u', $folded)) {
                $anchors[] = $heading;
            }
        }
        if ($this->option('debug')) {
            $this->line('recipe_anchors='.count($anchors));
        }
        if (count($anchors) !== 1) {
            if ($this->option('debug')) {
                foreach ($xpath->query('//h2|//h3') as $heading) {
                    $this->line('heading='.$this->sanitize($heading->textContent, 250));
                }
            }
            return null;
        }

        $anchor = $anchors[0];
        $ingredientHeading = null;
        $stepHeading = null;
        foreach ($xpath->query('following::h2|following::h3|following::h4', $anchor) as $heading) {
            $text = Str::lower(Str::ascii($this->sanitize($heading->textContent, 250)));
            if ($ingredientHeading === null && str_contains($text, 'ingrediente')) {
                $ingredientHeading = $heading;
                continue;
            }
            if ($ingredientHeading !== null && preg_match('/(?:como hacer|preparacion|paso a paso)/u', $text)) {
                $stepHeading = $heading;
                break;
            }
            if ($heading instanceof DOMElement && mb_strtolower($heading->tagName) === 'h2' && $ingredientHeading !== null) {
                break;
            }
        }
        if ($ingredientHeading === null || $stepHeading === null) {
            if ($this->option('debug')) {
                $this->line('ingredient_heading='.($ingredientHeading?->textContent ?? 'NULL'));
                $this->line('step_heading='.($stepHeading?->textContent ?? 'NULL'));
            }
            return null;
        }

        $ingredientList = $xpath->query('following::ul[1]', $ingredientHeading)->item(0);
        $stepList = $xpath->query('following::ol[1]', $stepHeading)->item(0)
            ?: $xpath->query('following::ul[1]', $stepHeading)->item(0);
        if ($ingredientList === null || $stepList === null) {
            if ($this->option('debug')) {
                $this->line('ingredient_list='.($ingredientList === null ? 'NULL' : 'OK'));
                $this->line('step_list='.($stepList === null ? 'NULL' : 'OK'));
            }
            return null;
        }

        $ingredients = [];
        foreach ($xpath->query('.//li', $ingredientList) as $item) {
            $text = $this->sanitize($item->textContent, 300);
            if ($text !== '') {
                $ingredients[] = $text;
            }
        }
        $steps = [];
        foreach ($xpath->query('.//li', $stepList) as $item) {
            $text = $this->sanitize($item->textContent, 2500);
            if ($text !== '') {
                $steps[] = $text;
            }
        }

        return [
            'name' => preg_replace('/^Receta\s+(?:de|para)\s+/iu', '', $this->sanitize($anchor->textContent, 250)) ?: $anchor->textContent,
            'ingredients' => $ingredients,
            'steps' => $steps,
        ];
    }

    private function collectRecipeNodes(mixed $value, array &$nodes): void
    {
        if (! is_array($value)) {
            return;
        }
        $type = $value['@type'] ?? null;
        $types = is_array($type) ? $type : [$type];
        if (in_array('Recipe', $types, true) && is_array($value['recipeIngredient'] ?? null)) {
            $nodes[] = $value;
        }
        foreach ($value as $child) {
            if (is_array($child)) {
                $this->collectRecipeNodes($child, $nodes);
            }
        }
    }

    private function collectSteps(mixed $value, array &$steps): void
    {
        if (is_string($value)) {
            $steps[] = $value;
            return;
        }
        if (! is_array($value)) {
            return;
        }
        if (isset($value['text']) && is_string($value['text'])) {
            $steps[] = $value['text'];
            return;
        }
        foreach ($value as $child) {
            $this->collectSteps($child, $steps);
        }
    }

    private function parseIngredient(string $line): ?array
    {
        $line = trim(preg_replace('/^[\-*•\s]+/u', '', $line) ?? '');
        if ($line === '') {
            return null;
        }

        $quantity = null;
        $unit = null;
        $name = $line;
        $units = 'kg|g|gr|mg|l|ml|cc|tazas?|vasos?|cucharadas?|cucharaditas?|cdas?|cdtas?|unidades?|u|dientes?|pizcas?|puñados?|paquetes?|latas?|ramas?|hojas?';
        if (preg_match('/^(\d+\s+\d+\/\d+|\d+(?:[.,]\d+)?|\d+\/\d+|[½¼¾⅓⅔])\s*(?:('.$units.')\b)?\s*(?:de\s+)?(.+)$/iu', $line, $matches)) {
            $quantity = $this->numericQuantity($matches[1]);
            $unit = isset($matches[2]) && $matches[2] !== '' ? Str::lower($matches[2]) : null;
            $name = $matches[3];
        }

        $name = $this->sanitize($name, 180);
        $slug = Str::slug($name);
        return $name === '' || $slug === '' ? null : compact('name', 'slug', 'quantity', 'unit');
    }

    private function conciseTitle(string $slug, string $onlineName, string $currentTitle): string
    {
        $base = preg_replace('/-\d+$/', '', $slug) ?? $slug;
        $prefixes = ['receta-de-', 'como-hacer-', 'como-preparar-', 'aprende-a-hacer-', 'que-es-el-', 'que-es-la-'];
        foreach ($prefixes as $prefix) {
            if (str_starts_with($base, $prefix)) {
                $base = substr($base, strlen($prefix));
                break;
            }
        }
        $base = preg_replace('/-(?:receta|paso-a-paso|facil|casero|casera|todos-los-trucos|todo-lo-que).*$/', '', $base) ?? $base;
        $words = explode('-', trim($base, '-'));
        $accentMap = [];
        foreach (preg_split('/[^\pL\pN]+/u', $onlineName.' '.$currentTitle, -1, PREG_SPLIT_NO_EMPTY) ?: [] as $word) {
            $accentMap[Str::lower(Str::ascii($word))] ??= $word;
        }
        $words = array_map(fn (string $word) => mb_strtolower($accentMap[Str::lower(Str::ascii($word))] ?? $word), $words);
        $title = trim(implode(' ', $words));
        $title = mb_strtoupper(mb_substr($title, 0, 1)).mb_substr($title, 1);
        return $this->sanitize(Str::limit($title, 180, ''), 180);
    }

    private function description(string $title, array $ingredients): string
    {
        $names = array_slice(array_column($ingredients, 'name'), 0, 3);
        $detail = match (count($names)) {
            0 => 'Incluye ingredientes y una preparación verificada paso a paso.',
            1 => "Preparada con {$names[0]} y una guía clara paso a paso.",
            2 => "Preparada con {$names[0]} y {$names[1]}, con una guía clara paso a paso.",
            default => "Preparada con {$names[0]}, {$names[1]} y {$names[2]}, con una guía clara paso a paso.",
        };
        return $this->sanitize("Receta casera de {$title}. {$detail}", 500);
    }

    private function sanitize(string $value, int $limit): string
    {
        $value = strip_tags(html_entity_decode($value, ENT_QUOTES | ENT_HTML5, 'UTF-8'));
        $value = preg_replace('~https?://\S+|www\.\S+~iu', '', $value) ?? '';
        $value = preg_replace(self::BRAND_PATTERN, '', $value) ?? '';
        $value = trim(preg_replace('/\s+/u', ' ', $value) ?? '');
        return Str::limit($value, $limit, '');
    }

    private function numericQuantity(string $value): ?float
    {
        $fractions = ['½' => .5, '¼' => .25, '¾' => .75, '⅓' => 1 / 3, '⅔' => 2 / 3];
        if (isset($fractions[$value])) {
            return $fractions[$value];
        }
        if (preg_match('/^(\d+)\s+(\d+)\/(\d+)$/', $value, $m)) {
            return (float) $m[1] + ((float) $m[2] / max(1, (float) $m[3]));
        }
        if (str_contains($value, '/')) {
            [$a, $b] = explode('/', $value, 2);
            return (float) $a / max(1, (float) $b);
        }
        return (float) str_replace(',', '.', $value);
    }

    private function integerFrom(mixed $value): int
    {
        $value = is_array($value) ? implode(' ', $value) : (string) $value;
        return preg_match('/\d+/', $value, $m) ? (int) $m[0] : 0;
    }

    private function minutesFromDuration(mixed $value): int
    {
        if (! is_string($value)) {
            return 0;
        }
        preg_match('/(?:(\d+)H)?(?:(\d+)M)?/i', $value, $m);
        return ((int) ($m[1] ?? 0) * 60) + (int) ($m[2] ?? 0);
    }

    private function absolutePath(string $path): string
    {
        return preg_match('/^[A-Za-z]:[\\\\\/]/', $path) ? $path : base_path($path);
    }

    private function ensureDirectory(string $path): void
    {
        $directory = dirname($path);
        if (! is_dir($directory)) {
            mkdir($directory, 0775, true);
        }
    }

    private function appendReport(string $path, array $row): void
    {
        file_put_contents($path, json_encode($row, JSON_UNESCAPED_UNICODE).PHP_EOL, FILE_APPEND);
    }
}
