<?php

namespace App\Console\Commands;

use App\Models\Ingredient;
use App\Models\Recipe;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use RuntimeException;

class ImportRecipeCatalog extends Command
{
    protected $signature = 'recipes:import
        {path : Absolute path to recipes_ready.json}
        {--dry-run : Validate and report without changing the database}
        {--limit= : Import only the first N valid records}';

    protected $description = 'Import a sanitized recipe catalog as private drafts without source images or attribution text';

    private const BRAND_PATTERN = '/paulina\s*cocina|paulinacocina|paulina/iu';
    private const URL_PATTERN = '~https?://\S+|www\.\S+~iu';

    public function handle(): int
    {
        $path = realpath((string) $this->argument('path'));
        if ($path === false || ! is_file($path)) {
            $this->error('The catalog file does not exist.');

            return self::FAILURE;
        }

        $catalog = json_decode(file_get_contents($path), true, 512, JSON_THROW_ON_ERROR);
        if (! is_array($catalog)) {
            throw new RuntimeException('The catalog root must be an array.');
        }

        $limit = $this->option('limit') !== null ? max(1, (int) $this->option('limit')) : null;
        $stats = ['valid' => 0, 'created' => 0, 'updated' => 0, 'rejected' => 0];
        $validated = [];

        foreach ($catalog as $index => $raw) {
            if ($limit !== null && count($validated) >= $limit) {
                break;
            }

            try {
                $validated[] = $this->sanitizeRecipe($raw, $index);
                $stats['valid']++;
            } catch (RuntimeException $exception) {
                $stats['rejected']++;
                $this->warn("Record {$index} rejected: {$exception->getMessage()}");
            }
        }

        if ($this->option('dry-run')) {
            $this->info(json_encode($stats, JSON_UNESCAPED_UNICODE));
            $this->info('Dry run complete. No database rows were changed.');

            return $stats['valid'] > 0 ? self::SUCCESS : self::FAILURE;
        }

        $bar = $this->output->createProgressBar(count($validated));
        foreach ($validated as $data) {
            DB::transaction(function () use ($data, &$stats): void {
                $recipe = Recipe::query()->firstOrNew(['slug' => $data['slug']]);
                $wasNew = ! $recipe->exists;
                $recipe->fill($data['recipe'])->save();

                $sync = [];
                foreach ($data['ingredients'] as $position => $item) {
                    $ingredient = Ingredient::query()->firstOrCreate(
                        ['slug' => $item['slug']],
                        ['name' => $item['name'], 'default_unit' => $item['unit']],
                    );
                    $sync[$ingredient->id] = [
                        'quantity' => $item['quantity'],
                        'unit' => $item['unit'],
                        'notes' => null,
                        'optional' => false,
                        'position' => $position + 1,
                    ];
                }
                $recipe->ingredients()->sync($sync);

                $recipe->steps()->delete();
                $recipe->steps()->createMany(array_map(
                    fn (string $instruction, int $position): array => [
                        'position' => $position + 1,
                        'instruction' => $instruction,
                    ],
                    $data['steps'],
                    array_keys($data['steps']),
                ));

                $stats[$wasNew ? 'created' : 'updated']++;
            });
            $bar->advance();
        }
        $bar->finish();
        $this->newLine(2);
        $this->info(json_encode($stats, JSON_UNESCAPED_UNICODE));
        $this->info('Imported as private drafts. Source URLs and downloaded images were not published.');

        return self::SUCCESS;
    }

    private function sanitizeRecipe(mixed $raw, int $index): array
    {
        if (! is_array($raw)) {
            throw new RuntimeException('not an object');
        }

        $title = $this->sanitizeText((string) ($raw['title'] ?? ''), 180);
        if ($title === '') {
            throw new RuntimeException('empty title after sanitization');
        }

        $category = $this->sanitizeText((string) (($raw['categories'][0] ?? null) ?: 'Recetas'), 80);
        if ($category === '') {
            $category = 'Recetas';
        }

        $ingredients = [];
        $seenIngredients = [];
        foreach (($raw['ingredients'] ?? []) as $line) {
            $parsed = $this->parseIngredient($this->sanitizeText((string) $line, 240));
            if ($parsed === null || isset($seenIngredients[$parsed['slug']])) {
                continue;
            }
            $seenIngredients[$parsed['slug']] = true;
            $ingredients[] = $parsed;
        }

        $steps = [];
        foreach (($raw['preparation'] ?? []) as $step) {
            $clean = $this->sanitizeText((string) $step, 3000);
            if ($clean !== '' && ! in_array($clean, $steps, true)) {
                $steps[] = $clean;
            }
        }

        if ($ingredients === [] || $steps === []) {
            throw new RuntimeException('missing usable ingredients or steps');
        }

        $sourceId = isset($raw['source_id']) && is_numeric($raw['source_id'])
            ? (string) ((int) $raw['source_id'])
            : substr(hash('sha256', (string) ($raw['slug'] ?? $title)), 0, 10);
        $cleanSourceSlug = Str::slug($this->sanitizeText((string) ($raw['slug'] ?? $title), 150));
        $payload = [
            'slug' => ($cleanSourceSlug !== '' ? $cleanSourceSlug : 'receta').'-'.$sourceId,
            'recipe' => [
                'title' => $title,
                'description' => "Receta de {$title}, pendiente de revisión editorial.",
                'category' => $category,
                'prep_minutes' => 0,
                'cook_minutes' => 0,
                'difficulty' => 'Fácil',
                'servings' => 2,
                'status' => 'draft',
                'image_url' => null,
                'published_at' => null,
                'source' => 'admin',
                'visibility' => 'private',
                'author_name' => null,
            ],
            'ingredients' => $ingredients,
            'steps' => $steps,
        ];

        $encoded = json_encode($payload, JSON_UNESCAPED_UNICODE | JSON_THROW_ON_ERROR);
        if (preg_match(self::BRAND_PATTERN, $encoded) || preg_match(self::URL_PATTERN, $encoded)) {
            throw new RuntimeException('forbidden brand or URL remained after sanitization');
        }

        return $payload;
    }

    private function sanitizeText(string $value, int $maxLength): string
    {
        $value = strip_tags(html_entity_decode($value, ENT_QUOTES | ENT_HTML5, 'UTF-8'));
        $value = preg_replace(self::URL_PATTERN, '', $value) ?? '';
        $value = preg_replace('/m[eé]todo\s+'.self::BRAND_PATTERN_BODY.'/iu', 'método casero', $value) ?? '';
        $value = preg_replace(self::BRAND_PATTERN, '', $value) ?? '';
        $value = preg_replace('/\s+([,.;:!?])/u', '$1', $value) ?? '';
        $value = trim(preg_replace('/\s+/u', ' ', $value) ?? '');

        return Str::limit($value, $maxLength, '');
    }

    private const BRAND_PATTERN_BODY = '(?:paulina\s*cocina|paulinacocina|paulina)';

    private function parseIngredient(string $line): ?array
    {
        $line = trim(preg_replace('/^[\-*•\d.)\s]+/u', '', $line) ?? '');
        if ($line === '' || $this->looksLikeNarrative($line)) {
            return null;
        }

        $quantity = null;
        $unit = null;
        $name = $line;
        $units = 'kg|g|gr|mg|l|ml|cc|tazas?|cucharadas?|cucharaditas?|cdas?|cdtas?|unidades?|u|dientes?|pizcas?|puñados?|paquetes?|latas?';
        if (preg_match('/^(\d+(?:[.,]\d+)?|\d+\/\d+|[½¼¾])\s*(?:('.$units.')\b)?\s*(?:de\s+)?(.+)$/iu', $line, $matches)) {
            $quantity = $this->numericQuantity($matches[1]);
            $unit = isset($matches[2]) && $matches[2] !== '' ? Str::lower($matches[2]) : null;
            $name = $matches[3];
        }

        $name = $this->sanitizeText($name, 120);
        $slug = Str::slug($name);
        if ($name === '' || $slug === '') {
            return null;
        }

        return ['name' => $name, 'slug' => $slug, 'quantity' => $quantity, 'unit' => $unit];
    }

    private function looksLikeNarrative(string $line): bool
    {
        $plain = trim(preg_replace('/\s+/u', ' ', strip_tags($line)) ?? '');

        return mb_strlen($plain) >= 100
            || (mb_strlen($plain) >= 75 && preg_match_all('/[.!?](?:\s|$)/u', $plain) >= 2);
    }

    private function numericQuantity(string $value): ?float
    {
        return match ($value) {
            '½' => 0.5,
            '¼' => 0.25,
            '¾' => 0.75,
            default => str_contains($value, '/')
                ? ((float) explode('/', $value)[0] / max(1.0, (float) explode('/', $value)[1]))
                : (float) str_replace(',', '.', $value),
        };
    }
}
