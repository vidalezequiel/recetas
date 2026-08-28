<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class RecipeResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $absoluteMediaUrl = static function (?string $path) use ($request): ?string {
            if (! $path) {
                return null;
            }

            return str_starts_with($path, 'http')
                ? $path
                : $request->getSchemeAndHttpHost().'/'.ltrim($path, '/');
        };

        return [
            'id' => $this->id,
            'slug' => $this->slug,
            'title' => $this->title,
            'description' => $this->description,
            'category' => $this->category,
            'content_type' => $this->content_type,
            'editorial_reason' => $this->editorial_reason,
            'prep_minutes' => $this->prep_minutes,
            'cook_minutes' => $this->cook_minutes,
            'total_minutes' => $this->prep_minutes + $this->cook_minutes,
            'difficulty' => $this->difficulty,
            'servings' => $this->servings,
            'status' => $this->status,
            'image_url' => $absoluteMediaUrl($this->image_url),
            'images' => $this->whenLoaded('images', fn () => $this->images->map(fn ($image) => [
                'id' => $image->image_id,
                'url' => $absoluteMediaUrl($image->path),
                'position' => $image->position,
                'is_primary' => (bool) $image->is_primary,
            ])),
            'source' => $this->source,
            'visibility' => $this->visibility,
            'author_name' => $this->author_name,
            'published_at' => $this->published_at,
            'ingredients' => $this->whenLoaded('ingredients', fn () => $this->ingredients->map(fn ($ingredient) => [
                'id' => $ingredient->id,
                'name' => $ingredient->name,
                'quantity' => $ingredient->pivot->quantity,
                'unit' => $ingredient->pivot->unit,
                'notes' => $ingredient->pivot->notes,
                'optional' => (bool) $ingredient->pivot->optional,
                'position' => $ingredient->pivot->position,
            ])),
            'steps' => $this->whenLoaded('steps', fn () => $this->steps->map(fn ($step) => [
                'position' => $step->position,
                'instruction' => $step->instruction,
                'duration_minutes' => $step->duration_minutes,
            ])),
            'updated_at' => $this->updated_at,
        ];
    }
}
