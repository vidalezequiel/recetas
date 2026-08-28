<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\RecipeRequest;
use App\Http\Resources\RecipeResource;
use App\Models\Ingredient;
use App\Models\Recipe;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

class RecipeController extends Controller
{
    public function index(): AnonymousResourceCollection
    {
        $summary = request()->boolean('summary');
        $recipes = Recipe::query()
            ->where('content_type', request('content_type', 'recipe'))
            ->when(! $summary, fn (Builder $query) => $query->with(['ingredients', 'steps', 'images']))
            ->when(request('status'), fn (Builder $query, string $status) => $query->where('status', $status))
            ->when(request('category'), fn (Builder $query, string $category) => $query->where('category', $category))
            ->when(request('search'), function (Builder $query, string $search) {
                $query->where(fn (Builder $nested) => $nested
                    ->where('title', 'like', "%{$search}%")
                    ->orWhere('description', 'like', "%{$search}%"));
            })
            ->latest('updated_at')
            ->paginate(min((int) request('per_page', 20), 100));

        return RecipeResource::collection($recipes)->additional([
            'catalog' => [
                'categories' => Recipe::query()
                    ->where('content_type', 'recipe')
                    ->where('status', 'published')
                    ->whereNotNull('category')
                    ->where('category', '!=', '')
                    ->distinct()
                    ->orderBy('category')
                    ->pluck('category')
                    ->values(),
            ],
        ]);
    }

    public function store(RecipeRequest $request): JsonResponse
    {
        $recipe = DB::transaction(fn () => $this->persist(new Recipe, $request->validated()));

        return (new RecipeResource($recipe))->response()->setStatusCode(201);
    }

    public function show(Recipe $recipe): RecipeResource
    {
        return new RecipeResource($recipe->load(['ingredients', 'steps', 'images']));
    }

    public function update(RecipeRequest $request, Recipe $recipe): RecipeResource
    {
        $recipe = DB::transaction(fn () => $this->persist($recipe, $request->validated()));

        return new RecipeResource($recipe);
    }

    public function destroy(Recipe $recipe): Response
    {
        $recipe->delete();

        return response()->noContent();
    }

    public function bulkStatus(): JsonResponse
    {
        $data = request()->validate([
            'ids' => ['required', 'array', 'min:1', 'max:2000'],
            'ids.*' => ['required', 'integer', 'distinct', 'exists:recipes,id'],
            'status' => ['required', 'in:draft,published'],
        ]);

        $published = $data['status'] === 'published';
        $count = Recipe::query()->whereKey($data['ids'])->update([
            'status' => $data['status'],
            'visibility' => $published ? 'public' : 'private',
            'published_at' => $published ? now() : null,
            'updated_at' => now(),
        ]);

        return response()->json(['updated' => $count, 'status' => $data['status']]);
    }

    private function persist(Recipe $recipe, array $data): Recipe
    {
        $ingredients = $data['ingredients'];
        $steps = $data['steps'];
        unset($data['ingredients'], $data['steps']);

        $data['slug'] = $this->uniqueSlug($data['slug'] ?? $data['title'], $recipe);
        $data['published_at'] = $data['status'] === 'published'
            ? ($recipe->published_at ?? now())
            : null;

        $recipe->fill($data)->save();

        $sync = [];
        foreach ($ingredients as $position => $item) {
            $ingredient = Ingredient::firstOrCreate(
                ['slug' => Str::slug($item['name'])],
                ['name' => $item['name'], 'default_unit' => $item['unit'] ?? null],
            );
            $sync[$ingredient->id] = [
                'quantity' => $item['quantity'] ?? null,
                'unit' => $item['unit'] ?? null,
                'notes' => $item['notes'] ?? null,
                'optional' => $item['optional'] ?? false,
                'position' => $position + 1,
            ];
        }
        $recipe->ingredients()->sync($sync);

        $recipe->steps()->delete();
        $recipe->steps()->createMany(array_map(
            fn (array $step, int $position) => [
                'position' => $position + 1,
                'instruction' => $step['instruction'],
                'duration_minutes' => $step['duration_minutes'] ?? null,
            ],
            $steps,
            array_keys($steps),
        ));

        return $recipe->load(['ingredients', 'steps', 'images']);
    }

    private function uniqueSlug(string $source, Recipe $recipe): string
    {
        $base = Str::slug($source) ?: 'receta';
        $slug = $base;
        $suffix = 2;

        while (Recipe::query()->where('slug', $slug)->whereKeyNot($recipe->getKey())->exists()) {
            $slug = "{$base}-{$suffix}";
            $suffix++;
        }

        return $slug;
    }
}
