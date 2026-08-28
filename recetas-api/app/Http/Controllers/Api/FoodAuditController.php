<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Http;
use RuntimeException;

class FoodAuditController extends Controller
{
    public function __invoke(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'type' => ['required', 'in:profile,product,recipe,plan,pantry,leftovers'],
            'subject' => ['required', 'array'],
            'profile' => ['required', 'array'],
        ]);

        $keyFile = config('services.gemini.key_file');
        if (! is_string($keyFile) || ! is_readable($keyFile)) {
            return response()->json(['message' => 'La clave de Gemini no está disponible.'], 503);
        }
        $apiKey = trim((string) file_get_contents($keyFile));
        if ($apiKey === '') {
            return response()->json(['message' => 'La clave de Gemini está vacía.'], 503);
        }

        $system = <<<'PROMPT'
Sos el auditor alimentario silencioso de una app argentina de cocina. Analizá el elemento contra el perfil suministrado.

Orden de prioridad:
1. Alergias, celiaquía, restricciones e indicaciones profesionales explícitas.
2. Condiciones de salud declaradas.
3. Objetivos nutricionales.
4. Presupuesto.

No diagnostiques, no indiques medicación, no prometas que un alimento es seguro y no reemplaces a un profesional. Si faltan cantidades o información nutricional, aclaralo y evitá conclusiones categóricas. Ante una patología, señalá conflictos evidentes y recomendá validar cambios relevantes con el profesional tratante. Diferenciá incompatibilidades concretas de simples oportunidades de mejora. Respondé en español rioplatense, de forma breve, y devolvé únicamente JSON válido según el esquema.
PROMPT;

        $input = json_encode([
            'type' => $validated['type'],
            'subject' => $validated['subject'],
            'profile' => $validated['profile'],
        ], JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);

        $model = config('services.gemini.model', 'gemini-2.5-flash');
        $response = Http::acceptJson()
            ->withHeaders(['x-goog-api-key' => $apiKey])
            ->timeout(45)
            ->post("https://generativelanguage.googleapis.com/v1beta/models/{$model}:generateContent", [
                'systemInstruction' => ['parts' => [['text' => $system]]],
                'contents' => [[
                    'role' => 'user',
                    'parts' => [['text' => $input]],
                ]],
                'generationConfig' => [
                    'temperature' => 0.2,
                    'thinkingConfig' => ['thinkingBudget' => 1024],
                    'responseMimeType' => 'application/json',
                    'responseSchema' => [
                        'type' => 'OBJECT',
                        'properties' => [
                            'level' => [
                                'type' => 'STRING',
                                'enum' => ['compatible', 'caution', 'needs_review'],
                            ],
                            'summary' => ['type' => 'STRING'],
                            'warnings' => [
                                'type' => 'ARRAY',
                                'items' => [
                                    'type' => 'OBJECT',
                                    'properties' => [
                                        'title' => ['type' => 'STRING'],
                                        'detail' => ['type' => 'STRING'],
                                        'severity' => [
                                            'type' => 'STRING',
                                            'enum' => ['info', 'warning', 'critical'],
                                        ],
                                    ],
                                    'required' => ['title', 'detail', 'severity'],
                                ],
                            ],
                            'suggestions' => [
                                'type' => 'ARRAY',
                                'items' => ['type' => 'STRING'],
                            ],
                        ],
                        'required' => ['level', 'summary', 'warnings', 'suggestions'],
                    ],
                ],
            ]);

        if (! $response->successful()) {
            report(new RuntimeException('Gemini audit error '.$response->status()));

            return response()->json(['message' => 'No se pudo completar la auditoría.'], 502);
        }

        $text = data_get($response->json(), 'candidates.0.content.parts.0.text');
        $payload = is_string($text) ? json_decode($text, true) : null;
        if (! is_array($payload) || ! isset($payload['level'], $payload['summary'])) {
            return response()->json(['message' => 'La auditoría devolvió una respuesta inválida.'], 502);
        }

        return response()->json([
            'data' => [
                'level' => (string) $payload['level'],
                'summary' => (string) $payload['summary'],
                'warnings' => is_array($payload['warnings'] ?? null) ? $payload['warnings'] : [],
                'suggestions' => is_array($payload['suggestions'] ?? null) ? $payload['suggestions'] : [],
                'model' => $model,
            ],
        ]);
    }
}
