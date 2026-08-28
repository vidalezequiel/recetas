class FoodProfile {
  const FoodProfile({
    required this.goals,
    required this.diets,
    required this.healthConditions,
    required this.allergies,
    required this.medicalNotes,
    required this.budget,
    required this.monthlyBudgetArs,
    required this.allowAiAnalysis,
    required this.completed,
  });

  factory FoodProfile.empty() => const FoodProfile(
    goals: [],
    diets: [],
    healthConditions: [],
    allergies: [],
    medicalNotes: '',
    budget: 'Moderado',
    monthlyBudgetArs: 0,
    allowAiAnalysis: false,
    completed: false,
  );

  factory FoodProfile.fromJson(Map<String, dynamic> json) => FoodProfile(
    goals: List<String>.from(json['goals'] as List<dynamic>? ?? const []),
    diets: List<String>.from(json['diets'] as List<dynamic>? ?? const []),
    healthConditions: List<String>.from(
      json['health_conditions'] as List<dynamic>? ?? const [],
    ),
    allergies: List<String>.from(
      json['allergies'] as List<dynamic>? ?? const [],
    ),
    medicalNotes: json['medical_notes'] as String? ?? '',
    budget: json['budget'] as String? ?? 'Moderado',
    monthlyBudgetArs: (json['monthly_budget_ars'] as num?)?.toDouble() ?? 0,
    allowAiAnalysis: json['allow_ai_analysis'] as bool? ?? false,
    completed: json['completed'] as bool? ?? false,
  );

  final List<String> goals;
  final List<String> diets;
  final List<String> healthConditions;
  final List<String> allergies;
  final String medicalNotes;
  final String budget;
  final double monthlyBudgetArs;
  final bool allowAiAnalysis;
  final bool completed;

  Map<String, dynamic> toJson() => {
    'goals': goals,
    'diets': diets,
    'health_conditions': healthConditions,
    'allergies': allergies,
    'medical_notes': medicalNotes,
    'budget': budget,
    'monthly_budget_ars': monthlyBudgetArs,
    'allow_ai_analysis': allowAiAnalysis,
    'completed': completed,
  };
}

const foodGoalOptions = <String>[
  'Comer equilibrado',
  'Ahorrar',
  'Bajas calorías',
  'Altas proteínas',
  'Aumentar de peso',
  'Mejorar hábitos',
];

const dietOptions = <String>[
  'Vegetariana',
  'Vegana',
  'Sin gluten',
  'Sin lactosa',
  'Baja en sodio',
];

const healthConditionOptions = <String>[
  'Diabetes',
  'Hipertensión',
  'Celiaquía',
  'Enfermedad renal',
  'Colesterol alto',
  'Problemas digestivos',
];
