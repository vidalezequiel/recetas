<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Services\SupermarketCatalogService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class SupermarketController extends Controller
{
    public function __invoke(Request $request, SupermarketCatalogService $catalog): JsonResponse
    {
        $validated = $request->validate([
            'products' => ['required', 'array', 'min:1', 'max:12'],
            'products.*' => ['required', 'string', 'max:80'],
        ]);

        $products = collect($validated['products'])
            ->map(fn (string $product) => trim($product))
            ->unique(fn (string $product) => mb_strtolower($product))
            ->values()
            ->all();

        return response()->json(['data' => $catalog->compare($products)]);
    }
}
