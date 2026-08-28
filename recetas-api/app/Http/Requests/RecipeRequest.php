<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class RecipeRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        $recipeId = $this->route('recipe')?->id;

        return [
            'slug' => ['nullable', 'string', 'max:180', Rule::unique('recipes')->ignore($recipeId)],
            'title' => ['required', 'string', 'max:180'],
            'description' => ['nullable', 'string', 'max:2000'],
            'category' => ['required', 'string', 'max:80'],
            'prep_minutes' => ['required', 'integer', 'min:0', 'max:1440'],
            'cook_minutes' => ['required', 'integer', 'min:0', 'max:1440'],
            'difficulty' => ['required', Rule::in(['Muy fácil', 'Fácil', 'Intermedia', 'Avanzada'])],
            'servings' => ['required', 'integer', 'min:1', 'max:100'],
            'status' => ['required', Rule::in(['draft', 'published'])],
            'image_url' => ['nullable', 'string', 'max:2048'],
            'source' => ['sometimes', Rule::in(['admin', 'user'])],
            'visibility' => ['sometimes', Rule::in(['public', 'private', 'community'])],
            'author_name' => ['nullable', 'string', 'max:100'],
            'ingredients' => ['required', 'array', 'min:1'],
            'ingredients.*.name' => ['required', 'string', 'max:120'],
            'ingredients.*.quantity' => ['nullable', 'numeric', 'min:0'],
            'ingredients.*.unit' => ['nullable', 'string', 'max:30'],
            'ingredients.*.notes' => ['nullable', 'string', 'max:180'],
            'ingredients.*.optional' => ['sometimes', 'boolean'],
            'steps' => ['required', 'array', 'min:1'],
            'steps.*.instruction' => ['required', 'string', 'max:3000'],
            'steps.*.duration_minutes' => ['nullable', 'integer', 'min:1', 'max:1440'],
        ];
    }
}
