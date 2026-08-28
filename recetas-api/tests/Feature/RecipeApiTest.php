<?php

namespace Tests\Feature;

use App\Models\Recipe;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class RecipeApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_it_lists_seeded_recipes_with_their_content(): void
    {
        $this->seed();

        $this->getJson('/api/recipes')
            ->assertOk()
            ->assertJsonCount(3, 'data')
            ->assertJsonPath('data.0.ingredients.0.name', 'Pechuga de pollo')
            ->assertJsonPath('data.0.steps.0.position', 1);
    }

    public function test_it_returns_a_lightweight_paginated_mobile_catalog(): void
    {
        $this->seed();

        $this->getJson('/api/recipes?status=published&summary=1&per_page=2')
            ->assertOk()
            ->assertJsonCount(2, 'data')
            ->assertJsonPath('meta.per_page', 2)
            ->assertJsonStructure(['catalog' => ['categories']])
            ->assertJsonMissingPath('data.0.ingredients')
            ->assertJsonMissingPath('data.0.steps');
    }

    public function test_it_creates_updates_and_deletes_a_recipe(): void
    {
        $payload = [
            'title' => 'Tortilla de papas', 'description' => 'Clásica y jugosa.',
            'category' => 'Cena', 'prep_minutes' => 15, 'cook_minutes' => 25,
            'difficulty' => 'Intermedia', 'servings' => 4, 'status' => 'draft',
            'ingredients' => [
                ['name' => 'Papas', 'quantity' => 700, 'unit' => 'g'],
                ['name' => 'Huevos', 'quantity' => 6, 'unit' => 'u'],
            ],
            'steps' => [
                ['instruction' => 'Cortar y cocinar las papas.'],
                ['instruction' => 'Mezclar con huevos y cuajar.'],
            ],
        ];

        $created = $this->postJson('/api/recipes', $payload)
            ->assertCreated()
            ->assertJsonPath('data.slug', 'tortilla-de-papas')
            ->assertJsonCount(2, 'data.ingredients');

        $id = $created->json('data.id');
        $payload['status'] = 'published';
        $payload['title'] = 'Tortilla de papas perfecta';

        $this->putJson("/api/recipes/{$id}", $payload)
            ->assertOk()
            ->assertJsonPath('data.status', 'published')
            ->assertJsonPath('data.title', 'Tortilla de papas perfecta');

        $this->deleteJson("/api/recipes/{$id}")->assertNoContent();
        $this->assertDatabaseMissing('recipes', ['id' => $id]);
    }

    public function test_a_user_can_submit_a_community_recipe_for_review(): void
    {
        $this->postJson('/api/recipes', [
            'title' => 'Guiso de la abuela',
            'description' => 'Una receta familiar.',
            'category' => 'Cena',
            'prep_minutes' => 20,
            'cook_minutes' => 40,
            'difficulty' => 'Fácil',
            'servings' => 4,
            'status' => 'draft',
            'source' => 'user',
            'visibility' => 'community',
            'author_name' => 'Eze',
            'ingredients' => [
                ['name' => 'Lentejas', 'quantity' => 500, 'unit' => 'g'],
            ],
            'steps' => [
                ['instruction' => 'Cocinar lentamente hasta que esté tierno.'],
            ],
        ])
            ->assertCreated()
            ->assertJsonPath('data.status', 'draft')
            ->assertJsonPath('data.source', 'user')
            ->assertJsonPath('data.visibility', 'community')
            ->assertJsonPath('data.author_name', 'Eze');

        $this->assertDatabaseHas('recipes', [
            'title' => 'Guiso de la abuela',
            'status' => 'draft',
            'source' => 'user',
        ]);
    }

    public function test_it_bulk_publishes_and_returns_recipes_to_draft(): void
    {
        $recipes = collect(range(1, 3))->map(fn (int $number) => Recipe::query()->create([
            'slug' => "receta-masiva-{$number}",
            'title' => "Receta masiva {$number}",
            'category' => 'Cena',
            'status' => 'draft',
            'visibility' => 'private',
        ]));

        $this->patchJson('/api/recipes/bulk-status', [
            'ids' => $recipes->pluck('id')->all(),
            'status' => 'published',
        ])->assertOk()->assertJsonPath('updated', 3);

        $this->assertDatabaseCount('recipes', 3);
        $this->assertSame(3, Recipe::query()->where('status', 'published')->where('visibility', 'public')->count());

        $this->patchJson('/api/recipes/bulk-status', [
            'ids' => $recipes->pluck('id')->all(),
            'status' => 'draft',
        ])->assertOk()->assertJsonPath('updated', 3);

        $this->assertSame(3, Recipe::query()->where('status', 'draft')->where('visibility', 'private')->count());
    }
}
