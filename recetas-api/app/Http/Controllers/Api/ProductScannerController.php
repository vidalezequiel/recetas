<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Http;
use RuntimeException;

class ProductScannerController extends Controller
{
    public function __invoke(Request $request): JsonResponse
    {
        set_time_limit(70);

        $validated = $request->validate([
            'image_base64' => ['required', 'string', 'max:12000000'],
            'mime_type' => ['required', 'in:image/jpeg,image/png,image/webp'],
        ]);

        $keyFile = config('services.gemini.key_file');
        if (! is_string($keyFile) || ! is_readable($keyFile)) {
            return response()->json(['message' => 'La clave de Gemini no está disponible.'], 503);
        }
        $apiKey = trim((string) file_get_contents($keyFile));
        $model = config('services.gemini.vision_model', 'gemini-2.5-flash-lite');

        $response = Http::acceptJson()
            ->withHeaders(['x-goog-api-key' => $apiKey])
            ->timeout(55)
            ->post("https://generativelanguage.googleapis.com/v1beta/models/{$model}:generateContent", [
                'contents' => [[
                    'role' => 'user',
                    'parts' => [
                        ['text' => 'Identificá el alimento o producto de la foto para cargarlo en una despensa argentina. Leé el envase si es visible. Inferí una cantidad breve, dónde se conserva y días hasta el vencimiento solo si hay una fecha legible. Si no hay cantidad o vencimiento visible, usá cadena vacía y null respectivamente.'],
                        ['inlineData' => [
                            'mimeType' => $validated['mime_type'],
                            'data' => $validated['image_base64'],
                        ]],
                    ],
                ]],
                'generationConfig' => [
                    'temperature' => 0.2,
                    'thinkingConfig' => ['thinkingBudget' => 0],
                    'responseMimeType' => 'application/json',
                    'responseSchema' => [
                        'type' => 'OBJECT',
                        'properties' => [
                            'name' => ['type' => 'STRING'],
                            'amount' => ['type' => 'STRING'],
                            'location' => ['type' => 'STRING', 'enum' => ['Heladera', 'Alacena', 'Freezer']],
                            'expiration_days' => ['type' => 'INTEGER', 'nullable' => true],
                            'confidence' => ['type' => 'NUMBER'],
                            'notes' => ['type' => 'STRING'],
                        ],
                        'required' => ['name', 'amount', 'location', 'confidence', 'notes'],
                    ],
                ],
            ]);

        if (! $response->successful()) {
            report(new RuntimeException('Gemini product scan error '.$response->status()));

            return response()->json(['message' => 'No pudimos reconocer el producto.'], 502);
        }

        $text = data_get($response->json(), 'candidates.0.content.parts.0.text');
        $product = is_string($text) ? json_decode($text, true) : null;
        if (! is_array($product) || trim((string) ($product['name'] ?? '')) === '') {
            return response()->json(['message' => 'No se reconoció ningún producto.'], 422);
        }

        return response()->json(['data' => $product]);
    }
}
