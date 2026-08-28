import 'package:flutter/material.dart';

class Recipe {
  const Recipe({
    required this.title,
    required this.description,
    required this.time,
    required this.difficulty,
    required this.match,
    required this.icon,
    required this.colors,
    required this.ingredients,
    required this.steps,
    this.servings = 2,
    this.id,
    this.category = 'Recetas',
    this.imageUrl,
  });

  final String title;
  final String description;
  final String time;
  final String difficulty;
  final String match;
  final IconData icon;
  final List<Color> colors;
  final List<RecipeIngredient> ingredients;
  final List<String> steps;
  final int servings;
  final int? id;
  final String category;
  final String? imageUrl;
}

class RecipeIngredient {
  const RecipeIngredient({
    required this.name,
    required this.quantity,
    required this.unit,
    required this.available,
  });

  final String name;
  final double? quantity;
  final String unit;
  final bool available;

  String amountFor(double scale) {
    if (quantity == null) return unit;
    final scaled = quantity! * scale;
    final number = scaled == scaled.roundToDouble()
        ? scaled.toInt().toString()
        : scaled.toStringAsFixed(1).replaceFirst('.', ',');
    return '$number $unit'.trim();
  }
}
