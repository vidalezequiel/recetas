<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Http;
use RuntimeException;

class AssistantController extends Controller
{
    public function __invoke(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'messages' => ['required', 'array', 'min:1', 'max:24'],
            'messages.*.role' => ['required', 'in:user,model'],
            'messages.*.text' => ['required', 'string', 'max:8000'],
            'context' => ['sometimes', 'array'],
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
Sos el asistente de una app argentina de cocina y organización del hogar. Respondé en español rioplatense, claro, inteligente y breve. Podés leer el contexto de la app incluido al final, incluyendo objetivos, alergias, restricciones y condiciones de salud cuando el usuario autorizó compartirlas. Priorizá siempre alergias, restricciones e indicaciones profesionales sobre objetivos generales. No diagnostiques, no indiques medicación ni reemplaces a un profesional de salud. También podés solicitar cambios controlados usando actions. Nunca afirmes que un cambio fue realizado si no incluís la action correspondiente. Actions permitidas: add_shopping_item con value texto; remove_shopping_item con value texto; set_household_size con el número entre 1 y 12 escrito como texto. No inventes precios: cuando te pregunten por precios, indicá que usen Comparar precios. Devolvé únicamente JSON válido según el esquema.
PROMPT;
        $context = json_encode($validated['context'] ?? [], JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
        $messages = collect($validated['messages']);
        while ($messages->isNotEmpty() && $messages->first()['role'] === 'model') {
            $messages->shift();
        }
        if ($messages->isEmpty()) {
            return response()->json(['message' => 'Falta un mensaje del usuario.'], 422);
        }
        $contents = $messages->map(fn (array $message) => [
            'role' => $message['role'],
            'parts' => [['text' => $message['text']]],
        ])->values()->all();
        $contents[count($contents) - 1]['parts'][0]['text'] .= "\n\nContexto actual de la app: {$context}";

        $model = config('services.gemini.model', 'gemini-2.5-flash');
        $response = Http::acceptJson()
            ->withHeaders(['x-goog-api-key' => $apiKey])
            ->timeout(45)
            ->post("https://generativelanguage.googleapis.com/v1beta/models/{$model}:generateContent", [
                'systemInstruction' => ['parts' => [['text' => $system]]],
                'contents' => $contents,
                'generationConfig' => [
                    'temperature' => 0.45,
                    'thinkingConfig' => ['thinkingBudget' => 1024],
                    'responseMimeType' => 'application/json',
                    'responseSchema' => [
                        'type' => 'OBJECT',
                        'properties' => [
                            'reply' => ['type' => 'STRING'],
                            'actions' => [
                                'type' => 'ARRAY',
                                'items' => [
                                    'type' => 'OBJECT',
                                    'properties' => [
                                        'type' => ['type' => 'STRING'],
                                        'value' => ['type' => 'STRING'],
                                    ],
                                    'required' => ['type', 'value'],
                                ],
                            ],
                        ],
                        'required' => ['reply', 'actions'],
                    ],
                ],
            ]);

        if (! $response->successful()) {
            report(new RuntimeException('Gemini API error '.$response->status()));

            return response()->json(['message' => 'El asistente no pudo responder.'], 502);
        }

        $text = data_get($response->json(), 'candidates.0.content.parts.0.text');
        $payload = is_string($text) ? json_decode($text, true) : null;
        if (! is_array($payload) || ! isset($payload['reply'])) {
            return response()->json(['message' => 'El asistente devolvió una respuesta inválida.'], 502);
        }

        return response()->json([
            'data' => [
                'reply' => (string) $payload['reply'],
                'actions' => is_array($payload['actions'] ?? null) ? $payload['actions'] : [],
                'model' => $model,
            ],
        ]);
    }
}
