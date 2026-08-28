<?php

namespace App\Console\Commands;

use App\Models\Recipe;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;

class CleanRecipeIngredients extends Command
{
    protected $signature = 'recipes:clean-ingredients
        {--dry-run : Report changes without modifying the database}
        {--report= : Optional JSON report path}';

    protected $description = 'Remove narrative paragraphs that were incorrectly imported as ingredients';

    public function handle(): int
    {
        $report = [];
        $affectedRecipes = [];

        Recipe::query()->with('ingredients')->orderBy('id')->each(function (Recipe $recipe) use (&$report, &$affectedRecipes): void {
            $removed = [];
            foreach ($recipe->ingredients as $ingredient) {
                if (! $this->looksLikeNarrative($ingredient->name)) {
                    continue;
                }

                $removed[] = [
                    'ingredient_id' => $ingredient->id,
                    'position' => $ingredient->pivot->position,
                    'text' => $ingredient->name,
                ];

                if (! $this->option('dry-run')) {
                    $recipe->ingredients()->detach($ingredient->id);
                }
            }

            if ($removed !== []) {
                $affectedRecipes[$recipe->id] = true;
                $report[] = [
                    'recipe_id' => $recipe->id,
                    'title' => $recipe->title,
                    'removed' => $removed,
                ];
            }
        });

        if (! $this->option('dry-run')) {
            DB::table('ingredients')
                ->whereNotExists(fn ($query) => $query->selectRaw('1')
                    ->from('ingredient_recipe')
                    ->whereColumn('ingredient_recipe.ingredient_id', 'ingredients.id'))
                ->delete();
        }

        if ($path = $this->option('report')) {
            $directory = dirname((string) $path);
            if (! is_dir($directory)) {
                mkdir($directory, 0775, true);
            }
            file_put_contents((string) $path, json_encode($report, JSON_PRETTY_PRINT | JSON_UNESCAPED_UNICODE));
        }

        $this->info(json_encode([
            'affected_recipes' => count($affectedRecipes),
            'removed_ingredient_rows' => array_sum(array_map(fn (array $row) => count($row['removed']), $report)),
            'dry_run' => (bool) $this->option('dry-run'),
        ], JSON_UNESCAPED_UNICODE));

        return self::SUCCESS;
    }

    private function looksLikeNarrative(string $line): bool
    {
        $plain = trim(preg_replace('/\s+/u', ' ', strip_tags($line)) ?? '');

        return mb_strlen($plain) >= 100
            || (mb_strlen($plain) >= 75 && preg_match_all('/[.!?](?:\s|$)/u', $plain) >= 2);
    }
}
