import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../models/recipe.dart';

class RecipeApi {
  static const _baseUrl = 'http://10.0.2.2:8000/api';

  static Future<RecipeCatalogPage> catalogPage({
    int page = 1,
    int perPage = 30,
    String search = '',
    String? category,
  }) async {
    final query = <String, String>{
      'status': 'published',
      'summary': '1',
      'page': '$page',
      'per_page': '$perPage',
      if (search.trim().isNotEmpty) 'search': search.trim(),
      if (category != null && category.isNotEmpty) 'category': category,
    };
    final response = await http
        .get(Uri.parse('$_baseUrl/recipes').replace(queryParameters: query))
        .timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) {
      throw Exception('API ${response.statusCode}');
    }
    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    final meta = payload['meta'] as Map<String, dynamic>;
    final catalog = payload['catalog'] as Map<String, dynamic>?;
    return RecipeCatalogPage(
      recipes: (payload['data'] as List<dynamic>)
          .map((item) => _recipeFromJson(item as Map<String, dynamic>))
          .toList(),
      page: meta['current_page'] as int? ?? page,
      lastPage: meta['last_page'] as int? ?? page,
      total: meta['total'] as int? ?? 0,
      categories: (catalog?['categories'] as List<dynamic>? ?? const [])
          .map((item) => item as String)
          .toList(),
    );
  }

  static Future<Recipe> recipe(int id) async {
    final response = await http
        .get(Uri.parse('$_baseUrl/recipes/$id'))
        .timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) {
      throw Exception('API ${response.statusCode}');
    }
    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    return _recipeFromJson(payload['data'] as Map<String, dynamic>);
  }

  static Future<List<Recipe>> publishedRecipes() async {
    final response = await http
        .get(Uri.parse('$_baseUrl/recipes?status=published&per_page=100'))
        .timeout(const Duration(seconds: 4));

    if (response.statusCode != 200) {
      throw Exception('API ${response.statusCode}');
    }

    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    final data = payload['data'] as List<dynamic>;
    return data
        .map((item) => _recipeFromJson(item as Map<String, dynamic>))
        .toList();
  }

  static Recipe _recipeFromJson(Map<String, dynamic> json) {
    final category = json['category'] as String? ?? 'Cena';
    final visual = _visualFor(category);
    final ingredients = (json['ingredients'] as List<dynamic>? ?? []).map((
      raw,
    ) {
      final item = raw as Map<String, dynamic>;
      return RecipeIngredient(
        name: item['name'] as String,
        quantity: item['quantity'] == null
            ? null
            : double.tryParse('${item['quantity']}'),
        unit: item['unit'] as String? ?? '',
        available: true,
      );
    }).toList();

    return Recipe(
      id: json['id'] as int?,
      title: json['title'] as String,
      description: json['description'] as String? ?? '',
      time: '${json['total_minutes']} min',
      difficulty: json['difficulty'] as String? ?? 'Fácil',
      match: 'Receta del catálogo',
      icon: visual.$1,
      colors: visual.$2,
      servings: json['servings'] as int? ?? 2,
      category: category,
      imageUrl: _mobileUrl(json['image_url'] as String?),
      ingredients: ingredients,
      steps: (json['steps'] as List<dynamic>? ?? [])
          .map((raw) => (raw as Map<String, dynamic>)['instruction'] as String)
          .toList(),
    );
  }

  static String? _mobileUrl(String? value) {
    if (value == null || value.isEmpty) return null;
    return value
        .replaceFirst('http://127.0.0.1:8000', 'http://10.0.2.2:8000')
        .replaceFirst('http://localhost:8000', 'http://10.0.2.2:8000');
  }

  static (IconData, List<Color>) _visualFor(String category) {
    return switch (category.toLowerCase()) {
      'pastas' => (
        Icons.ramen_dining_rounded,
        const [Color(0xFFE57752), Color(0xFF8B2F31)],
      ),
      'saludable' || 'vegetariano' => (
        Icons.eco_rounded,
        const [Color(0xFF7EA66A), Color(0xFF315E49)],
      ),
      _ => (
        Icons.rice_bowl_rounded,
        const [Color(0xFFE4A34D), Color(0xFF94512E)],
      ),
    };
  }
}

class RecipeCatalogPage {
  const RecipeCatalogPage({
    required this.recipes,
    required this.page,
    required this.lastPage,
    required this.total,
    required this.categories,
  });

  final List<Recipe> recipes;
  final int page;
  final int lastPage;
  final int total;
  final List<String> categories;
}
