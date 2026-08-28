<?php

namespace App\Services;

use Illuminate\Http\Client\Pool;
use Illuminate\Http\Client\Response;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Str;

class SupermarketCatalogService
{
    private const STORES = [
        'changomas' => ['name' => 'ChangoMás', 'base_url' => 'https://www.masonline.com.ar'],
        'carrefour' => ['name' => 'Carrefour', 'base_url' => 'https://www.carrefour.com.ar'],
        'jumbo' => ['name' => 'Jumbo', 'base_url' => 'https://www.jumbo.com.ar'],
    ];

    public function compare(array $products): array
    {
        $jobs = [];
        foreach (self::STORES as $storeKey => $store) {
            foreach ($products as $productIndex => $query) {
                $intent = $this->intentFor($query);
                $jobs["{$storeKey}:{$productIndex}"] = [
                    'store' => $storeKey,
                    'query' => $query,
                    'intent' => $intent,
                    'url' => $store['base_url'].'/api/catalog_system/pub/products/search/'.rawurlencode($intent['search_query']).'?_from=0&_to=49',
                ];
            }
        }

        $responses = Http::pool(function (Pool $pool) use ($jobs) {
            $requests = [];
            foreach ($jobs as $key => $job) {
                $requests[] = $pool->as($key)
                    ->acceptJson()
                    ->withUserAgent('RecetasApp/1.0 price comparison')
                    ->connectTimeout(8)
                    ->timeout(25)
                    ->get($job['url']);
            }

            return $requests;
        });

        $candidates = [];
        foreach ($jobs as $key => $job) {
            $response = $responses[$key] ?? null;
            $candidates[$job['store']][$job['query']] = $response instanceof Response && $response->successful()
                ? $this->extractCandidates($response->json() ?? [], $job['intent'], self::STORES[$job['store']]['base_url'])
                : [];
        }

        return collect(self::STORES)->map(function (array $store, string $storeKey) use ($products, $candidates) {
            $tiers = collect(['economy', 'moderate', 'premium'])->mapWithKeys(function (string $tier) use ($products, $candidates, $storeKey) {
                $items = collect($products)->map(fn (string $query) => $this->pickTier(
                    $candidates[$storeKey][$query] ?? [],
                    $tier,
                    $query,
                ))->values()->all();

                return [$tier => [
                    'items' => $items,
                    'total' => round(collect($items)->sum('price'), 2),
                    'complete' => collect($items)->every(fn (array $item) => $item['available']),
                ]];
            })->all();

            return [
                'id' => $storeKey,
                'name' => $store['name'],
                'website' => $store['base_url'],
                'tiers' => $tiers,
            ];
        })->values()->all();
    }

    private function extractCandidates(array $catalog, array $intent, string $baseUrl): array
    {
        $sorted = collect($catalog)
            ->flatMap(function (array $product) use ($baseUrl, $intent) {
                $name = (string) ($product['productName'] ?? '');
                $brand = (string) ($product['brand'] ?? '');
                $categories = implode(' ', $product['categories'] ?? []);
                if (! $this->matchesIntent($name, $brand, $categories, $intent)) {
                    return [];
                }
                $score = $this->relevanceScore($name, $brand, $categories, $intent);

                return collect($product['items'] ?? [])->flatMap(function (array $sku) use ($product, $baseUrl, $name, $score) {
                    return collect($sku['sellers'] ?? [])->map(function (array $seller) use ($product, $sku, $baseUrl, $name, $score) {
                        $offer = $seller['commertialOffer'] ?? [];
                        $price = (float) ($offer['Price'] ?? 0);
                        if ($price <= 0 || (int) ($offer['AvailableQuantity'] ?? 0) <= 0) {
                            return null;
                        }

                        $link = (string) ($product['link'] ?? '');
                        if ($link !== '' && ! str_starts_with($link, 'http')) {
                            $link = $baseUrl.'/'.ltrim($link, '/');
                        }

                        return [
                            'name' => $name,
                            'brand' => (string) ($product['brand'] ?? ''),
                            'price' => $price,
                            'list_price' => (float) ($offer['ListPrice'] ?? $price),
                            'image_url' => $sku['images'][0]['imageUrl'] ?? null,
                            'url' => $link,
                            'score' => $score,
                        ];
                    })->filter();
                });
            })
            ->filter()
            ->sortByDesc('score')
            ->unique(fn (array $item) => $this->normalize($item['name']).'|'.$item['price'])
            ->take(30)
            ->sortBy('price')
            ->values();

        if ($sorted->count() >= 4) {
            $median = (float) $sorted[(int) floor(($sorted->count() - 1) / 2)]['price'];
            $comparable = $sorted->filter(fn (array $item) => $item['price'] >= $median * 0.3
                && $item['price'] <= $median * 3)->values();
            if ($comparable->count() >= 3) {
                $sorted = $comparable;
            }
        }

        return $sorted->all();
    }

    private function intentFor(string $query): array
    {
        $normalized = $this->normalize($query);
        $tokens = collect(explode(' ', $normalized))
            ->reject(fn (string $token) => in_array($token, ['de', 'del', 'la', 'el', 'para', 'con', 'sin', 'liquida', 'liquido'], true))
            ->reject(fn (string $token) => preg_match('/^\d+(?:[.,]\d+)?$/', $token) === 1)
            ->reject(fn (string $token) => in_array($token, ['g', 'gr', 'grs', 'kg', 'l', 'lt', 'lts', 'ml', 'cc', 'u'], true))
            ->filter(fn (string $token) => mb_strlen($token) > 1)
            ->values()
            ->all();
        $amount = $this->extractAmount($normalized);
        $intent = [
            'query' => $query,
            'search_query' => $query,
            'alternatives' => [$tokens],
            'excluded' => [],
            'excluded_patterns' => [],
            'preferred' => [],
            'prefixes' => [],
            'strict_prefix' => false,
            'category_any' => [],
            'target_amount' => $amount,
            'target_explicit' => $amount !== null,
        ];

        if ($this->containsToken($normalized, 'leche')) {
            $required = ['leche'];
            foreach (['entera', 'descremada', 'semidescremada'] as $kind) {
                if ($this->containsToken($normalized, $kind)) {
                    $required[] = $kind;
                }
            }
            $powder = $this->containsToken($normalized, 'polvo');
            $intent['alternatives'] = [$required];
            $intent['prefixes'] = ['leche'];
            $intent['strict_prefix'] = true;
            $intent['category_any'] = ['leche'];
            $intent['excluded'] = $powder
                ? ['liquida', 'larga vida', 'sachet']
                : ['polvo', 'formula', 'maternizada', 'infantil', 'nestum', 'condensada', 'chocolatada'];
            if (in_array('entera', $required, true) && ! $powder) {
                $intent['excluded'] = [
                    ...$intent['excluded'],
                    'descremada',
                    'semidescremada',
                    'liviana',
                    'light',
                ];
                $intent['excluded_patterns'][] = '/\b2\s*%/u';
            }
            $intent['preferred'] = $powder ? ['polvo'] : ['larga vida', 'sachet', 'botella', 'fresca'];
            $intent['target_amount'] ??= $powder ? ['value' => 800.0, 'dimension' => 'weight'] : ['value' => 1000.0, 'dimension' => 'volume'];
        } elseif ($this->containsToken($normalized, 'manteca')) {
            $intent['alternatives'] = [['manteca']];
            $intent['prefixes'] = ['manteca'];
            $intent['strict_prefix'] = true;
            $intent['category_any'] = ['manteca'];
            $intent['excluded'] = ['palmerita', 'gallet', 'mug', 'taza', 'aroma', 'sabor', 'corporal', 'mantecado'];
            $intent['target_amount'] ??= ['value' => 200.0, 'dimension' => 'weight'];
        } elseif ($this->containsToken($normalized, 'arroz')) {
            $required = ['arroz'];
            foreach (['integral', 'parboil', 'yamani', 'largo', 'fino', 'carnaroli'] as $kind) {
                if ($this->containsToken($normalized, $kind)) {
                    $required[] = $kind;
                }
            }
            $intent['alternatives'] = [$required];
            $intent['prefixes'] = ['arroz'];
            $intent['strict_prefix'] = true;
            $intent['category_any'] = ['/arroz/', 'granos y semillas'];
            $intent['excluded'] = ['nestum', 'infantil', 'gallet', 'tostad', 'bebida', 'harina', 'inflado', 'cereal'];
            foreach (['integral', 'parboil', 'yamani', 'carnaroli'] as $kind) {
                if (! $this->containsToken($normalized, $kind)) {
                    $intent['excluded'][] = $kind;
                }
            }
            $intent['target_amount'] ??= ['value' => 1000.0, 'dimension' => 'weight'];
        } elseif ($this->containsToken($normalized, 'salsa')) {
            $intent['prefixes'] = ['salsa'];
            $intent['strict_prefix'] = true;
            if ($this->containsToken($normalized, 'tomate') || $normalized === 'salsa') {
                $intent['alternatives'] = [
                    ['salsa', 'tomate'],
                    ['salsa', 'filetto'],
                    ['salsa', 'pomarola'],
                    ['salsa', 'tuco'],
                    ['salsa', 'bolognesa'],
                    ['salsa', 'portuguesa'],
                    ['salsa', 'italiana'],
                ];
                $intent['category_any'] = ['salsa de tomate', 'pastas secas y salsas'];
                $intent['excluded'] = ['chocolate', 'caramelo', 'helado', 'topping'];
                $intent['preferred'] = ['tomate', 'filetto', 'pomarola'];
                $intent['target_amount'] ??= ['value' => 340.0, 'dimension' => 'weight'];
            }
        } elseif (str_contains($normalized, 'masa') && str_contains($normalized, 'tarta')) {
            $intent['search_query'] = 'tapas pascualina';
            $intent['alternatives'] = [
                ['masa', 'tarta'],
                ['tapa', 'tarta'],
                ['tapa', 'pascualina'],
                ['pascualina'],
            ];
            $intent['category_any'] = ['tarta', 'pascualina'];
            $intent['prefixes'] = ['tapa', 'tapas', 'masa'];
            $intent['strict_prefix'] = true;
            $intent['excluded'] = ['rellena', 'individual preparada'];
        } elseif ($this->containsToken($normalized, 'oreo')) {
            $intent['search_query'] = 'oreo';
            $oreoTokens = ['oreo'];
            if ($this->containsToken($normalized, 'original')) {
                $oreoTokens[] = 'original';
            }
            $intent['alternatives'] = [$oreoTokens];
            $intent['category_any'] = ['gallet'];
            $intent['prefixes'] = ['galleta', 'galletas', 'galletita', 'galletitas'];
            $intent['excluded'] = ['alfajor', 'helado', 'torta'];
            if (in_array('original', $oreoTokens, true)) {
                $intent['excluded'] = [...$intent['excluded'], 'chocolate', 'frutilla', 'menta', 'golden', 'vainilla'];
            }
            $intent['target_amount'] ??= ['value' => 118.0, 'dimension' => 'weight'];
        } elseif ($this->containsToken($normalized, 'oregano')) {
            $intent['alternatives'] = [['oregano']];
            $intent['category_any'] = ['condimento', 'especia'];
            $intent['prefixes'] = ['oregano'];
            $intent['strict_prefix'] = true;
            $intent['excluded'] = ['pan', 'provoleta', 'queso', 'gallet'];
            $intent['target_amount'] ??= ['value' => 25.0, 'dimension' => 'weight'];
        }

        return $intent;
    }

    private function matchesIntent(string $name, string $brand, string $categories, array $intent): bool
    {
        $normalizedName = $this->normalize($name);
        $normalizedBrand = $this->normalize($brand);
        $normalizedCategories = $this->normalize($categories);
        $searchable = trim($normalizedName.' '.$normalizedBrand);

        foreach ($intent['excluded'] as $excluded) {
            if (str_contains($searchable.' '.$normalizedCategories, $this->normalize($excluded))) {
                return false;
            }
        }
        foreach ($intent['excluded_patterns'] as $pattern) {
            if (preg_match($pattern, $name) === 1) {
                return false;
            }
        }

        $matchesAlternative = collect($intent['alternatives'])->contains(
            fn (array $alternative) => collect($alternative)->every(
                fn (string $token) => $this->containsToken($searchable, $token),
            ),
        );
        if (! $matchesAlternative) {
            return false;
        }

        if ($intent['prefixes'] !== []) {
            $prefixMatch = collect($intent['prefixes'])->contains(
                fn (string $prefix) => str_starts_with($normalizedName, $this->normalize($prefix).' ')
                    || $normalizedName === $this->normalize($prefix),
            );
            $categoryMatch = collect($intent['category_any'])->contains(
                fn (string $category) => str_contains($normalizedCategories, $this->normalize($category)),
            );
            if (($intent['strict_prefix'] && ! $prefixMatch)
                || (! $intent['strict_prefix'] && ! $prefixMatch && ! $categoryMatch)) {
                return false;
            }
        }

        $target = $intent['target_amount'];
        $candidateAmount = $this->extractAmount($normalizedName);
        if ($target !== null && $candidateAmount !== null && $target['dimension'] === $candidateAmount['dimension']) {
            $ratio = $candidateAmount['value'] / max($target['value'], 0.01);
            $minimum = $intent['target_explicit'] ? 0.72 : 0.55;
            $maximum = $intent['target_explicit'] ? 1.38 : 1.80;
            if ($ratio < $minimum || $ratio > $maximum) {
                return false;
            }
        }

        return true;
    }

    private function relevanceScore(string $name, string $brand, string $categories, array $intent): int
    {
        $normalizedName = $this->normalize($name);
        $normalizedBrand = $this->normalize($brand);
        $normalizedCategories = $this->normalize($categories);
        $score = 0;

        foreach ($intent['alternatives'] as $alternative) {
            $matched = collect($alternative)->filter(
                fn (string $token) => $this->containsToken($normalizedName, $token),
            )->count();
            $score = max($score, $matched * 30);
        }
        foreach ($intent['preferred'] as $preferred) {
            if (str_contains($normalizedName.' '.$normalizedCategories, $this->normalize($preferred))) {
                $score += 12;
            }
        }
        foreach ($intent['category_any'] as $category) {
            if (str_contains($normalizedCategories, $this->normalize($category))) {
                $score += 20;
                break;
            }
        }
        foreach ($intent['prefixes'] as $prefix) {
            if (str_starts_with($normalizedName, $this->normalize($prefix).' ')) {
                $score += 35;
                break;
            }
        }
        if (str_contains($normalizedBrand, $this->normalize($intent['query']))) {
            $score += 5;
        }

        $target = $intent['target_amount'];
        $candidateAmount = $this->extractAmount($normalizedName);
        if ($target !== null && $candidateAmount !== null && $target['dimension'] === $candidateAmount['dimension']) {
            $difference = abs($candidateAmount['value'] - $target['value']) / max($target['value'], 0.01);
            $score += max(0, (int) round(25 * (1 - $difference)));
        }

        return $score;
    }

    private function extractAmount(string $text): ?array
    {
        preg_match_all('/(\d+(?:[.,]\d+)?)\s*(kg|kilos?|g|grs?|gramos?|lts?|litros?|l|ml|cc|unidades?|u)\b/u', $text, $matches, PREG_SET_ORDER);
        if ($matches === []) {
            return null;
        }
        $match = end($matches);
        $value = (float) str_replace(',', '.', $match[1]);
        $unit = $match[2];

        return match (true) {
            str_starts_with($unit, 'kg'), str_starts_with($unit, 'kilo') => ['value' => $value * 1000, 'dimension' => 'weight'],
            in_array($unit, ['g', 'gr', 'grs'], true), str_starts_with($unit, 'gramo') => ['value' => $value, 'dimension' => 'weight'],
            in_array($unit, ['l', 'lt', 'lts'], true), str_starts_with($unit, 'litro') => ['value' => $value * 1000, 'dimension' => 'volume'],
            in_array($unit, ['ml', 'cc'], true) => ['value' => $value, 'dimension' => 'volume'],
            default => ['value' => $value, 'dimension' => 'count'],
        };
    }

    private function containsToken(string $text, string $token): bool
    {
        $normalizedText = $this->normalize($text);
        $normalizedToken = $this->normalize($token);

        return preg_match('/(?:^|\s)'.preg_quote($normalizedToken, '/').'(?:\s|$)/u', $normalizedText) === 1;
    }

    private function normalize(string $value): string
    {
        return trim(preg_replace('/[^a-z0-9]+/u', ' ', Str::lower(Str::ascii($value))) ?? '');
    }

    private function pickTier(array $candidates, string $tier, string $query): array
    {
        if ($candidates === []) {
            return [
                'query' => $query,
                'name' => 'Sin resultados disponibles',
                'brand' => '',
                'price' => 0,
                'list_price' => 0,
                'image_url' => null,
                'url' => null,
                'available' => false,
            ];
        }

        $index = match ($tier) {
            'economy' => 0,
            'moderate' => (int) floor((count($candidates) - 1) / 2),
            'premium' => (int) ceil((count($candidates) - 1) * 0.85),
        };
        $candidate = $candidates[$index];
        unset($candidate['score']);

        return ['query' => $query, ...$candidate, 'available' => true];
    }
}
