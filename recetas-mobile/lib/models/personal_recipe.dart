class PersonalIngredient {
  const PersonalIngredient({required this.name, this.quantity, this.unit = ''});

  final String name;
  final double? quantity;
  final String unit;

  Map<String, dynamic> toJson() => {
    'name': name,
    'quantity': quantity,
    'unit': unit,
  };

  factory PersonalIngredient.fromJson(Map<String, dynamic> json) {
    return PersonalIngredient(
      name: json['name'] as String? ?? '',
      quantity: (json['quantity'] as num?)?.toDouble(),
      unit: json['unit'] as String? ?? '',
    );
  }
}

class PersonalRecipe {
  const PersonalRecipe({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.minutes,
    required this.servings,
    required this.ingredients,
    required this.steps,
    required this.shared,
  });

  final String id;
  final String title;
  final String description;
  final String category;
  final int minutes;
  final int servings;
  final List<PersonalIngredient> ingredients;
  final List<String> steps;
  final bool shared;

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'category': category,
    'minutes': minutes,
    'servings': servings,
    'ingredients': ingredients.map((item) => item.toJson()).toList(),
    'steps': steps,
    'shared': shared,
  };

  factory PersonalRecipe.fromJson(Map<String, dynamic> json) {
    return PersonalRecipe(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      category: json['category'] as String? ?? 'Casera',
      minutes: json['minutes'] as int? ?? 30,
      servings: json['servings'] as int? ?? 2,
      ingredients: (json['ingredients'] as List<dynamic>? ?? [])
          .map(
            (item) => PersonalIngredient.fromJson(item as Map<String, dynamic>),
          )
          .toList(),
      steps: List<String>.from(json['steps'] as List<dynamic>? ?? []),
      shared: json['shared'] as bool? ?? false,
    );
  }
}
