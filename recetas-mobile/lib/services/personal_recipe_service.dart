import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/personal_recipe.dart';

class PersonalRecipeService {
  static const _storageKey = 'personal_recipes_v1';
  static const _apiBase = 'http://10.0.2.2:8000/api';

  Future<List<PersonalRecipe>> load() async {
    final preferences = await SharedPreferences.getInstance();
    final encoded = preferences.getString(_storageKey);
    if (encoded == null) return [];

    final items = jsonDecode(encoded) as List<dynamic>;
    return items
        .map((item) => PersonalRecipe.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<void> save(List<PersonalRecipe> recipes) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      _storageKey,
      jsonEncode(recipes.map((recipe) => recipe.toJson()).toList()),
    );
  }

  Future<void> submitForReview(PersonalRecipe recipe) async {
    final response = await http.post(
      Uri.parse('$_apiBase/recipes'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'title': recipe.title,
        'description': recipe.description,
        'category': recipe.category,
        'prep_minutes': recipe.minutes,
        'cook_minutes': 0,
        'difficulty': 'Fácil',
        'servings': recipe.servings,
        'status': 'draft',
        'source': 'user',
        'visibility': 'community',
        'author_name': 'Eze',
        'ingredients': recipe.ingredients.map((item) => item.toJson()).toList(),
        'steps': recipe.steps,
      }),
    );

    if (response.statusCode != 201) {
      throw Exception('No se pudo enviar la receta (${response.statusCode}).');
    }
  }
}
