<?php

namespace App\Console\Commands;

use App\Models\Recipe;
use Illuminate\Console\Command;
use Illuminate\Support\Str;

class NormalizeRecipeCopy extends Command
{
    protected $signature = 'recipes:normalize-copy
        {--dry-run : Build and validate proposals without changing recipes}
        {--report= : Optional path for a JSON before/after report}';

    protected $description = 'Replace editorial SEO headlines with dish names and concise catalog descriptions';

    public function handle(): int
    {
        $recipes = Recipe::query()->with('ingredients')->orderBy('id')->get();
        $report = [];
        $seenTitles = [];
        $changed = 0;
        $editorial = 0;

        foreach ($recipes as $recipe) {
            $editorialReason = $this->editorialReason($recipe->slug, $recipe->title, $recipe->category);
            if ($editorialReason !== null) {
                $editorial++;
                $report[] = [
                    'id' => $recipe->id,
                    'content_type' => 'editorial',
                    'editorial_reason' => $editorialReason,
                    'before_title' => $recipe->title,
                    'after_title' => $recipe->title,
                    'before_description' => $recipe->description,
                    'after_description' => $recipe->description,
                ];

                if ($recipe->content_type !== 'editorial' || $recipe->editorial_reason !== $editorialReason) {
                    $changed++;
                    if (! $this->option('dry-run')) {
                        $recipe->update([
                            'content_type' => 'editorial',
                            'editorial_reason' => $editorialReason,
                        ]);
                    }
                }
                continue;
            }

            $title = $this->titleFromSlug($recipe->slug, $recipe->title);
            $key = Str::lower($title);
            if (isset($seenTitles[$key])) {
                $title .= ' · '.$recipe->id;
            }
            $seenTitles[Str::lower($title)] = true;
            $description = $this->description($title, $recipe->ingredients->pluck('name')->all());

            $report[] = [
                'id' => $recipe->id,
                'content_type' => 'recipe',
                'editorial_reason' => null,
                'before_title' => $recipe->title,
                'after_title' => $title,
                'before_description' => $recipe->description,
                'after_description' => $description,
            ];

            if ($recipe->title !== $title || $recipe->description !== $description || $recipe->content_type !== 'recipe' || $recipe->editorial_reason !== null) {
                $changed++;
                if (! $this->option('dry-run')) {
                    $recipe->update([
                        'title' => $title,
                        'description' => $description,
                        'content_type' => 'recipe',
                        'editorial_reason' => null,
                    ]);
                }
            }
        }

        if ($path = $this->option('report')) {
            $directory = dirname((string) $path);
            if (! is_dir($directory)) {
                mkdir($directory, 0775, true);
            }
            file_put_contents((string) $path, json_encode($report, JSON_PRETTY_PRINT | JSON_UNESCAPED_UNICODE));
        }

        $this->info(json_encode([
            'recipes' => $recipes->count(),
            'changed' => $changed,
            'individual_recipes' => $recipes->count() - $editorial,
            'editorial_posts' => $editorial,
            'duplicate_titles_resolved' => collect($report)->filter(fn (array $row) => str_contains($row['after_title'], ' · '))->count(),
            'dry_run' => (bool) $this->option('dry-run'),
        ], JSON_UNESCAPED_UNICODE));

        return self::SUCCESS;
    }

    private function editorialReason(string $slug, string $title, ?string $category): ?string
    {
        $slug = preg_replace('/-\d+$/', '', $this->fold($slug)) ?? $this->fold($slug);
        $title = $this->fold($title);
        $category = $this->fold((string) $category);

        $editorialCategories = [
            'info muy util', 'otras historias', 'curiosidades', 'recopilaciones',
            'listas raritas y no', 'otros posts',
        ];
        if (in_array($category, $editorialCategories, true)) {
            return 'editorial_category';
        }

        if (preg_match('/^\d+\s+(?:recetas|ideas|formas|opciones|desayunos|almuerzos|cenas|postres|platos|tragos)\b/u', $title)) {
            return 'numbered_collection';
        }

        if (preg_match('/\b\d+\s+(?:recetas|ideas|formas|opciones)\b/u', $title)
            && preg_match('/\b(?:recetas|ideas|formas|opciones|mealprep|meal prep)\b/u', $title)) {
            return 'multi_recipe_collection';
        }

        if (preg_match('/^(?:que es|todo sobre|guia|la guia|una guia|tipos de)\b/u', $title)
            && preg_match('/\b(?:formas|tipos|trucos|guia|todo|consejos|recetas)\b/u', $title)) {
            return 'informational_article';
        }

        if (preg_match('/\b(?:meal-prep|menu-semanal|tipos-de|ideas-para|ideas-de)\b/u', $slug)) {
            return 'editorial_slug';
        }

        return null;
    }

    private function titleFromSlug(string $slug, string $original): string
    {
        $slug = preg_replace('/-\d+$/', '', $slug) ?? $slug;
        $prefixes = [
            'te-cuento-como-hacer-en-el-', 'te-cuento-como-hacer-', 'te-contamos-que-son-',
            'aprende-a-hacer-', 'aprende-como-hacer-', 'como-se-prepara-el-', 'como-se-prepara-la-',
            'como-se-prepara-', 'como-hacer-un-', 'como-hacer-una-', 'como-hacer-el-', 'como-hacer-la-',
            'como-hacer-', 'como-preparar-', 'receta-facil-y-sencilla-de-', 'receta-facil-de-',
            'receta-original-de-', 'receta-uruguaya-de-', 'receta-de-', 'la-mejor-receta-de-',
            'la-receta-ideal-para-hacer-un-', 'la-receta-ideal-para-hacer-una-', 'la-receta-ideal-para-hacer-',
            'la-receta-de-', 'una-guia-para-hacer-', 'que-es-el-', 'que-es-la-', 'que-es-',
            'todo-sobre-el-', 'todo-sobre-la-', 'todo-sobre-', 'descubre-la-receta-original-de-',
            'descubre-el-', 'descubre-la-', 'descubre-', 'asi-se-hace-la-autentica-', 'asi-se-hace-el-autentico-',
        ];
        foreach ($prefixes as $prefix) {
            if (str_starts_with($slug, $prefix)) {
                $slug = substr($slug, strlen($prefix));
                break;
            }
        }

        $slug = preg_replace(
            '/-(?:receta-y|receta-facil|video|paso-a-paso|todo-lo-que|tips|trucos|consejos|historia-y-origen)(?:-|$).*$/',
            '',
            $slug,
        ) ?? $slug;
        $slug = preg_replace('/-\d+-(?:ideas|formas|platos|consejos|recetas|opciones)(?:-|$).*$/', '', $slug) ?? $slug;
        $slug = trim($slug, '-');
        if ($slug === '') {
            $slug = Str::slug(Str::before($original, ':')) ?: 'receta';
        }

        $originalWords = preg_split('/[^\pL\pN×]+/u', $original, -1, PREG_SPLIT_NO_EMPTY) ?: [];
        $accentMap = [];
        foreach ($originalWords as $word) {
            $accentMap[$this->fold($word)] ??= $word;
        }

        $words = explode('-', $slug);
        $words = array_map(function (string $word) use ($accentMap): string {
            $matched = $accentMap[$this->fold($word)] ?? $word;

            return mb_strtolower($matched);
        }, $words);
        $title = trim(implode(' ', $words));
        $title = $this->ucfirst($title);

        return Str::limit($title, 180, '');
    }

    private function description(string $title, array $ingredientNames): string
    {
        $ingredients = [];
        foreach ($ingredientNames as $name) {
            $name = trim(preg_replace('/\s+/u', ' ', strip_tags((string) $name)) ?? '');
            if ($name !== '' && ! in_array(Str::lower($name), array_map([Str::class, 'lower'], $ingredients), true)) {
                $ingredients[] = $name;
            }
            if (count($ingredients) === 3) {
                break;
            }
        }

        $detail = match (count($ingredients)) {
            0 => 'Incluye ingredientes y una preparación detallada paso a paso.',
            1 => 'Preparada con '.$ingredients[0].' e instrucciones claras paso a paso.',
            2 => 'Preparada con '.$ingredients[0].' y '.$ingredients[1].', con instrucciones claras paso a paso.',
            default => 'Preparada con '.$ingredients[0].', '.$ingredients[1].' y '.$ingredients[2].', con instrucciones claras paso a paso.',
        };

        return Str::limit('Receta casera de '.$title.'. '.$detail, 500, '');
    }

    private function fold(string $value): string
    {
        return Str::lower(Str::ascii($value));
    }

    private function ucfirst(string $value): string
    {
        return mb_strtoupper(mb_substr($value, 0, 1)).mb_substr($value, 1);
    }
}
