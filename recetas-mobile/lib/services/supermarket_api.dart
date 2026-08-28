import 'dart:convert';

import 'package:http/http.dart' as http;

class StoreComparison {
  const StoreComparison({
    required this.id,
    required this.name,
    required this.website,
    required this.tiers,
  });

  final String id;
  final String name;
  final String website;
  final Map<String, BasketTier> tiers;

  factory StoreComparison.fromJson(Map<String, dynamic> json) {
    final tiers = json['tiers'] as Map<String, dynamic>;
    return StoreComparison(
      id: json['id'] as String,
      name: json['name'] as String,
      website: json['website'] as String,
      tiers: tiers.map(
        (key, value) =>
            MapEntry(key, BasketTier.fromJson(value as Map<String, dynamic>)),
      ),
    );
  }
}

class BasketTier {
  const BasketTier({
    required this.items,
    required this.total,
    required this.complete,
  });

  final List<StoreProduct> items;
  final double total;
  final bool complete;

  factory BasketTier.fromJson(Map<String, dynamic> json) {
    return BasketTier(
      items: (json['items'] as List<dynamic>)
          .map((item) => StoreProduct.fromJson(item as Map<String, dynamic>))
          .toList(),
      total: (json['total'] as num).toDouble(),
      complete: json['complete'] as bool? ?? false,
    );
  }
}

class StoreProduct {
  const StoreProduct({
    required this.query,
    required this.name,
    required this.brand,
    required this.price,
    required this.available,
    this.imageUrl,
    this.url,
  });

  final String query;
  final String name;
  final String brand;
  final double price;
  final bool available;
  final String? imageUrl;
  final String? url;

  factory StoreProduct.fromJson(Map<String, dynamic> json) {
    return StoreProduct(
      query: json['query'] as String,
      name: json['name'] as String,
      brand: json['brand'] as String? ?? '',
      price: (json['price'] as num).toDouble(),
      available: json['available'] as bool? ?? false,
      imageUrl: json['image_url'] as String?,
      url: json['url'] as String?,
    );
  }
}

class SupermarketApi {
  static const _endpoint = 'http://10.0.2.2:8000/api/supermarkets/compare';

  Future<List<StoreComparison>> compare(List<String> products) async {
    final response = await http
        .post(
          Uri.parse(_endpoint),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({'products': products}),
        )
        .timeout(const Duration(seconds: 40));
    if (response.statusCode != 200) {
      throw Exception('No se pudo consultar los supermercados.');
    }
    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    return (payload['data'] as List<dynamic>)
        .map((store) => StoreComparison.fromJson(store as Map<String, dynamic>))
        .toList();
  }
}
