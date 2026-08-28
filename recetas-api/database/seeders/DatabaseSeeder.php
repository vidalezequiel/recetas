<?php

namespace Database\Seeders;

use App\Models\Ingredient;
use App\Models\Recipe;
use Illuminate\Database\Seeder;
use Illuminate\Support\Str;

class DatabaseSeeder extends Seeder
{
    public function run(): void
    {
        $this->recipe([
            'slug' => 'pollo-dorado-arroz-cremoso', 'title' => 'Pollo dorado con arroz cremoso',
            'description' => 'Reconfortante, simple y listo en una sola sartén.', 'category' => 'Cena',
            'prep_minutes' => 10, 'cook_minutes' => 20, 'difficulty' => 'Fácil',
            'servings' => 2, 'status' => 'published', 'published_at' => now(),
        ], [
            ['Pechuga de pollo', 350, 'g'], ['Arroz', 160, 'g'], ['Cebolla', 1, 'u'],
            ['Ajo', 1, 'diente'], ['Caldo', 450, 'ml'], ['Crema', 100, 'ml'],
            ['Queso rallado', 40, 'g'], ['Aceite de oliva', 1, 'cda'], ['Perejil', 1, 'puñado'],
        ], [
            'Cortar el pollo en cubos y condimentarlo.',
            'Dorar el pollo en una sartén amplia y reservar.',
            'Rehogar cebolla y ajo; agregar el arroz.',
            'Sumar el caldo y cocinar hasta que el arroz esté cremoso.',
            'Incorporar pollo, crema y queso. Terminar con perejil.',
        ]);

        $this->recipe([
            'slug' => 'pasta-rapida-despensa', 'title' => 'Pasta rápida de la despensa',
            'description' => 'Cremosa, intensa y con muy pocas cosas.', 'category' => 'Pastas',
            'prep_minutes' => 5, 'cook_minutes' => 15, 'difficulty' => 'Muy fácil',
            'servings' => 2, 'status' => 'published', 'published_at' => now(),
        ], [
            ['Pasta seca', 200, 'g'], ['Tomates', 2, 'u'], ['Ajo', 2, 'dientes'],
            ['Queso crema', 100, 'g'], ['Aceite de oliva', 2, 'cdas'], ['Albahaca', 1, 'puñado'],
        ], [
            'Hervir la pasta hasta que quede al dente.',
            'Dorar el ajo y agregar los tomates.',
            'Sumar queso crema y agua de cocción.',
            'Incorporar la pasta y terminar con albahaca.',
        ]);

        $this->recipe([
            'slug' => 'salteado-fresco-verduras', 'title' => 'Salteado fresco de verduras',
            'description' => 'Liviano, crocante y adaptable a lo que haya.', 'category' => 'Saludable',
            'prep_minutes' => 10, 'cook_minutes' => 15, 'difficulty' => 'Fácil',
            'servings' => 2, 'status' => 'draft',
        ], [
            ['Brócoli', 1, 'u'], ['Zanahoria', 1, 'u'], ['Morrón', 1, 'u'],
            ['Cebolla morada', 1, 'u'], ['Salsa de soja', 2, 'cdas'], ['Jengibre', 1, 'cdita'],
            ['Semillas de sésamo', 1, 'cda'], ['Arroz cocido', 250, 'g'],
        ], [
            'Cortar las verduras en piezas similares.',
            'Calentar muy bien una sartén o wok.',
            'Saltear las verduras por tandas.',
            'Agregar soja y jengibre; servir sobre arroz.',
        ]);
    }

    private function recipe(array $attributes, array $ingredients, array $steps): void
    {
        $recipe = Recipe::updateOrCreate(['slug' => $attributes['slug']], $attributes);
        $sync = [];

        foreach ($ingredients as $position => [$name, $quantity, $unit]) {
            $ingredient = Ingredient::firstOrCreate(
                ['slug' => Str::slug($name)],
                ['name' => $name, 'default_unit' => $unit],
            );
            $sync[$ingredient->id] = [
                'quantity' => $quantity, 'unit' => $unit,
                'position' => $position + 1, 'optional' => false,
            ];
        }

        $recipe->ingredients()->sync($sync);
        $recipe->steps()->delete();
        foreach ($steps as $position => $instruction) {
            $recipe->steps()->create(['position' => $position + 1, 'instruction' => $instruction]);
        }
    }
}
