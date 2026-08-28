<?php

namespace Tests\Feature;

use Illuminate\Support\Facades\Http;
use Tests\TestCase;

class AssistantAndSupermarketApiTest extends TestCase
{
    public function test_it_compares_three_supermarkets(): void
    {
        Http::fake(fn () => Http::response([
            [
                'productName' => 'Leche entera 1 litro',
                'brand' => 'Marca',
                'link' => '/leche',
                'items' => [[
                    'images' => [['imageUrl' => 'https://example.com/leche.jpg']],
                    'sellers' => [[
                        'commertialOffer' => [
                            'Price' => 1500,
                            'ListPrice' => 1700,
                            'AvailableQuantity' => 20,
                        ],
                    ]],
                ]],
            ],
        ], 206));

        $this->postJson('/api/supermarkets/compare', ['products' => ['leche']])
            ->assertOk()
            ->assertJsonCount(3, 'data')
            ->assertJsonPath('data.0.name', 'ChangoMás')
            ->assertJsonPath('data.0.tiers.economy.total', 1500)
            ->assertJsonPath('data.1.name', 'Carrefour')
            ->assertJsonPath('data.2.name', 'Jumbo');
    }

    public function test_it_rejects_catalog_false_positives(): void
    {
        $product = fn (string $name, string $category, float $price) => [
            'productName' => $name,
            'brand' => 'Marca',
            'categories' => [$category],
            'link' => '/producto',
            'items' => [[
                'images' => [],
                'sellers' => [[
                    'commertialOffer' => [
                        'Price' => $price,
                        'ListPrice' => $price,
                        'AvailableQuantity' => 20,
                    ],
                ]],
            ]],
        ];

        Http::fake(fn () => Http::response([
            $product('Leche en polvo entera 800 g', '/Lácteos/Leche en polvo/', 4300),
            $product('Leche entera líquida 1 L', '/Lácteos/Leches larga vida/', 1900),
            $product('Palmeritas de manteca 200 g', '/Panadería/Galletitas/', 3200),
            $product('Manteca clásica 200 g', '/Lácteos/Mantecas/', 4100),
            $product('Nestum arroz 225 g', '/Alimentos infantiles/', 4800),
            $product('Arroz largo fino 1 kg', '/Almacén/Arroz/', 2100),
            $product('Salsa de chocolate 310 g', '/Repostería/Salsas/', 5300),
            $product('Salsa pomarola 340 g', '/Almacén/Salsa de tomate/', 1700),
        ], 206));

        $this->postJson('/api/supermarkets/compare', [
            'products' => [
                'Leche entera líquida 1 L',
                'Manteca 200 g',
                'Arroz largo fino 1 kg',
                'Salsa de tomate 340 g',
            ],
        ])
            ->assertOk()
            ->assertJsonPath('data.0.tiers.economy.items.0.name', 'Leche entera líquida 1 L')
            ->assertJsonPath('data.0.tiers.economy.items.1.name', 'Manteca clásica 200 g')
            ->assertJsonPath('data.0.tiers.economy.items.2.name', 'Arroz largo fino 1 kg')
            ->assertJsonPath('data.0.tiers.economy.items.3.name', 'Salsa pomarola 340 g');
    }

    public function test_it_returns_structured_assistant_actions(): void
    {
        $keyFile = tempnam(sys_get_temp_dir(), 'gemini-test-');
        file_put_contents($keyFile, 'test-key');
        config()->set('services.gemini.key_file', $keyFile);

        Http::fake([
            'generativelanguage.googleapis.com/*' => Http::response([
                'candidates' => [[
                    'content' => ['parts' => [[
                        'text' => json_encode([
                            'reply' => 'Listo, sumé leche.',
                            'actions' => [['type' => 'add_shopping_item', 'value' => 'Leche']],
                        ]),
                    ]]],
                ]],
            ]),
        ]);

        try {
            $this->postJson('/api/assistant/chat', [
                'messages' => [
                    ['role' => 'model', 'text' => 'Hola, ¿en qué te ayudo?'],
                    ['role' => 'user', 'text' => 'Sumá leche'],
                ],
                'context' => ['shopping_list' => []],
            ])
                ->assertOk()
                ->assertJsonPath('data.reply', 'Listo, sumé leche.')
                ->assertJsonPath('data.actions.0.type', 'add_shopping_item');
        } finally {
            unlink($keyFile);
        }
    }

    public function test_it_recognizes_a_product_from_an_image(): void
    {
        $keyFile = tempnam(sys_get_temp_dir(), 'gemini-scan-test-');
        file_put_contents($keyFile, 'test-key');
        config()->set('services.gemini.key_file', $keyFile);

        Http::fake([
            'generativelanguage.googleapis.com/*' => Http::response([
                'candidates' => [[
                    'content' => ['parts' => [[
                        'text' => json_encode([
                            'name' => 'Leche descremada',
                            'amount' => '1 l',
                            'location' => 'Heladera',
                            'expiration_days' => 12,
                            'confidence' => 0.94,
                            'notes' => 'Etiqueta legible',
                        ]),
                    ]]],
                ]],
            ]),
        ]);

        try {
            $this->postJson('/api/assistant/scan-product', [
                'image_base64' => base64_encode('fake-image'),
                'mime_type' => 'image/jpeg',
            ])
                ->assertOk()
                ->assertJsonPath('data.name', 'Leche descremada')
                ->assertJsonPath('data.location', 'Heladera')
                ->assertJsonPath('data.expiration_days', 12);
        } finally {
            unlink($keyFile);
        }
    }

    public function test_it_audits_a_recipe_against_the_food_profile(): void
    {
        $keyFile = tempnam(sys_get_temp_dir(), 'gemini-audit-test-');
        file_put_contents($keyFile, 'test-key');
        config()->set('services.gemini.key_file', $keyFile);

        Http::fake([
            'generativelanguage.googleapis.com/*' => Http::response([
                'candidates' => [[
                    'content' => ['parts' => [[
                        'text' => json_encode([
                            'level' => 'caution',
                            'summary' => 'Conviene revisar el sodio.',
                            'warnings' => [[
                                'title' => 'Sodio',
                                'detail' => 'La receta puede no ser adecuada para una dieta baja en sodio.',
                                'severity' => 'warning',
                            ]],
                            'suggestions' => ['Usar una versión sin sal agregada.'],
                        ]),
                    ]]],
                ]],
            ]),
        ]);

        try {
            $this->postJson('/api/assistant/audit', [
                'type' => 'recipe',
                'subject' => [
                    'title' => 'Sopa',
                    'ingredients' => [['name' => 'Caldo en cubo']],
                ],
                'profile' => [
                    'goals' => ['Comer equilibrado'],
                    'health_conditions' => ['Hipertensión'],
                ],
            ])
                ->assertOk()
                ->assertJsonPath('data.level', 'caution')
                ->assertJsonPath('data.warnings.0.title', 'Sodio');
        } finally {
            unlink($keyFile);
        }
    }
}
