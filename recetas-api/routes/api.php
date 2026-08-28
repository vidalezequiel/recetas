<?php

use App\Http\Controllers\Api\AssistantController;
use App\Http\Controllers\Api\FoodAuditController;
use App\Http\Controllers\Api\IngredientController;
use App\Http\Controllers\Api\ProductScannerController;
use App\Http\Controllers\Api\RecipeController;
use App\Http\Controllers\Api\SupermarketController;
use Illuminate\Support\Facades\Route;

Route::get('/ingredients', [IngredientController::class, 'index']);
Route::patch('/recipes/bulk-status', [RecipeController::class, 'bulkStatus']);
Route::apiResource('recipes', RecipeController::class);
Route::post('/assistant/chat', AssistantController::class);
Route::post('/assistant/audit', FoodAuditController::class);
Route::post('/assistant/scan-product', ProductScannerController::class);
Route::post('/supermarkets/compare', SupermarketController::class);
