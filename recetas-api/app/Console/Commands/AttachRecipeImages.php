<?php

namespace App\Console\Commands;

use App\Models\Recipe;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;

class AttachRecipeImages extends Command
{
    protected $signature = 'recipes:attach-images
        {catalog : Absolute path to recipes_ready.json}
        {images : Absolute path to the downloaded WebP directory}
        {--dry-run : Validate mappings and files without changing storage or database}';

    protected $description = 'Copy all available recipe images to public storage and attach galleries';

    public function handle(): int
    {
        $catalogPath = realpath((string) $this->argument('catalog'));
        $imagesPath = realpath((string) $this->argument('images'));
        if ($catalogPath === false || ! is_file($catalogPath) || $imagesPath === false || ! is_dir($imagesPath)) {
            $this->error('Catalog or images directory was not found.');

            return self::FAILURE;
        }

        $records = json_decode(file_get_contents($catalogPath), true, 512, JSON_THROW_ON_ERROR);
        $stats = [
            'recipes_mapped' => 0, 'recipes_missing' => 0, 'recipes_without_images' => 0,
            'image_refs' => 0, 'unique_files_copied' => 0, 'missing_files' => 0,
        ];
        $copied = [];
        $work = [];

        foreach ($records as $raw) {
            $sourceId = isset($raw['source_id']) ? (int) $raw['source_id'] : 0;
            $recipe = $sourceId > 0
                ? Recipe::query()->where('slug', 'like', '%-'.$sourceId)->first()
                : null;
            if (! $recipe) {
                $stats['recipes_missing']++;
                continue;
            }

            $images = [];
            foreach (($raw['images'] ?? []) as $image) {
                if (($image['download_status'] ?? null) !== 'ok' || empty($image['id'])) {
                    continue;
                }
                $source = $imagesPath.DIRECTORY_SEPARATOR.$image['id'].'.webp';
                if (! is_file($source) || filesize($source) === 0) {
                    $stats['missing_files']++;
                    continue;
                }
                $destination = 'recipes/'.$image['id'].'.webp';
                $images[] = [
                    'image_id' => (string) $image['id'],
                    'source' => $source,
                    'destination' => $destination,
                    'path' => '/storage/'.$destination,
                ];
            }

            if ($images === []) {
                $stats['recipes_without_images']++;
                continue;
            }
            $stats['recipes_mapped']++;
            $stats['image_refs'] += count($images);
            $work[] = [$recipe, $images];
        }

        if ($this->option('dry-run')) {
            $stats['unique_files_copied'] = count(array_unique(array_merge(...array_map(
                fn (array $item): array => array_column($item[1], 'image_id'),
                $work,
            ))));
            $this->info(json_encode($stats, JSON_UNESCAPED_UNICODE));
            $this->info('Dry run complete. No files or database rows were changed.');

            return $stats['recipes_missing'] === 0 && $stats['missing_files'] === 0 ? self::SUCCESS : self::FAILURE;
        }

        $bar = $this->output->createProgressBar(count($work));
        foreach ($work as [$recipe, $images]) {
            foreach ($images as $image) {
                if (! isset($copied[$image['image_id']])) {
                    if (! Storage::disk('public')->exists($image['destination'])) {
                        $stream = fopen($image['source'], 'rb');
                        Storage::disk('public')->put($image['destination'], $stream);
                        if (is_resource($stream)) {
                            fclose($stream);
                        }
                    }
                    $copied[$image['image_id']] = true;
                }
            }

            DB::transaction(function () use ($recipe, $images): void {
                $ids = [];
                foreach ($images as $position => $image) {
                    $ids[] = $image['image_id'];
                    $recipe->images()->updateOrCreate(
                        ['image_id' => $image['image_id']],
                        [
                            'path' => $image['path'],
                            'position' => $position + 1,
                            'is_primary' => $position === 0,
                        ],
                    );
                }
                $recipe->images()->whereNotIn('image_id', $ids)->delete();
                $recipe->update(['image_url' => $images[0]['path']]);
            });
            $bar->advance();
        }
        $bar->finish();
        $this->newLine(2);
        $stats['unique_files_copied'] = count($copied);
        $this->info(json_encode($stats, JSON_UNESCAPED_UNICODE));

        return self::SUCCESS;
    }
}
