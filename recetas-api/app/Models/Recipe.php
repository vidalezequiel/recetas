<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Recipe extends Model
{
    use HasFactory;

    protected $fillable = [
        'slug', 'title', 'description', 'category', 'prep_minutes',
        'cook_minutes', 'difficulty', 'servings', 'status',
        'image_url', 'published_at',
        'source', 'visibility', 'author_name',
        'content_type', 'editorial_reason',
    ];

    protected function casts(): array
    {
        return ['published_at' => 'datetime'];
    }

    public function ingredients(): BelongsToMany
    {
        return $this->belongsToMany(Ingredient::class)
            ->withPivot(['quantity', 'unit', 'notes', 'position', 'optional'])
            ->orderByPivot('position');
    }

    public function steps(): HasMany
    {
        return $this->hasMany(RecipeStep::class)->orderBy('position');
    }

    public function images(): HasMany
    {
        return $this->hasMany(RecipeImage::class)->orderBy('position');
    }
}
