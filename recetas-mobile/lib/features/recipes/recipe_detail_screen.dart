import 'package:flutter/material.dart';

import '../../models/recipe.dart';
import '../../services/app_data_service.dart';
import '../../services/food_audit_api.dart';
import '../../services/food_profile_service.dart';
import 'cooking_mode_screen.dart';

class RecipeDetailScreen extends StatefulWidget {
  const RecipeDetailScreen({super.key, required this.recipe});

  final Recipe recipe;

  @override
  State<RecipeDetailScreen> createState() => _RecipeDetailScreenState();
}

class _RecipeDetailScreenState extends State<RecipeDetailScreen> {
  late int _servings = widget.recipe.servings;
  bool _isFavorite = false;

  @override
  void initState() {
    super.initState();
    _useHouseholdSize();
    _runAudit();
  }

  Future<void> _useHouseholdSize() async {
    final size = await AppDataService().householdSize();
    if (mounted) setState(() => _servings = size);
  }

  Future<void> _runAudit() async {
    final profile = await FoodProfileService().load();
    if (!profile.completed || !profile.allowAiAnalysis || !mounted) return;
    try {
      final recipe = widget.recipe;
      await FoodAuditApi().audit(
        type: 'recipe',
        profile: profile,
        subject: {
          'title': recipe.title,
          'description': recipe.description,
          'servings': recipe.servings,
          'ingredients': recipe.ingredients
              .map(
                (item) => {
                  'name': item.name,
                  'quantity': item.quantity,
                  'unit': item.unit,
                },
              )
              .toList(),
        },
      );
    } catch (_) {
      // La receta sigue disponible si la personalización no tiene conexión.
    }
  }

  @override
  Widget build(BuildContext context) {
    final recipe = widget.recipe;
    final available = recipe.ingredients.where((item) => item.available).length;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F5EF),
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 340,
            pinned: true,
            backgroundColor: recipe.colors.last,
            foregroundColor: Colors.white,
            leading: Padding(
              padding: const EdgeInsets.all(7),
              child: IconButton.filled(
                tooltip: 'Volver',
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF171713),
                ),
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back_rounded),
              ),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.all(7),
                child: IconButton.filled(
                  tooltip: _isFavorite
                      ? 'Quitar de favoritos'
                      : 'Guardar receta',
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF171713),
                  ),
                  onPressed: () => setState(() => _isFavorite = !_isFavorite),
                  icon: Icon(
                    _isFavorite
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: _isFavorite ? const Color(0xFFD84A4A) : null,
                  ),
                ),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: recipe.colors,
                  ),
                ),
                child: Stack(
                  children: [
                    Positioned(
                      right: -35,
                      bottom: 14,
                      child: Container(
                        width: 245,
                        height: 245,
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white38, width: 9),
                          boxShadow: const [
                            BoxShadow(
                              color: Colors.black26,
                              blurRadius: 28,
                              offset: Offset(0, 14),
                            ),
                          ],
                        ),
                        child: Icon(
                          recipe.icon,
                          color: Colors.white,
                          size: 126,
                        ),
                      ),
                    ),
                    Positioned(
                      left: 22,
                      bottom: 28,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black38,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: const Text(
                          'RECETA RECOMENDADA',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            letterSpacing: 1.2,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 28, 22, 120),
            sliver: SliverList.list(
              children: [
                Text(
                  recipe.title,
                  style: Theme.of(
                    context,
                  ).textTheme.displaySmall?.copyWith(fontSize: 38),
                ),
                const SizedBox(height: 12),
                Text(
                  recipe.description,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: _Fact(
                        icon: Icons.schedule_rounded,
                        value: recipe.time,
                        label: 'TIEMPO',
                      ),
                    ),
                    Expanded(
                      child: _Fact(
                        icon: Icons.signal_cellular_alt_rounded,
                        value: recipe.difficulty,
                        label: 'NIVEL',
                      ),
                    ),
                    Expanded(
                      child: _Fact(
                        icon: Icons.inventory_2_outlined,
                        value: '$available/${recipe.ingredients.length}',
                        label: 'TENÉS',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 34),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Ingredientes',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: const Color(0xFFE1DED4)),
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: 'Menos porciones',
                            onPressed: _servings > 1
                                ? () => setState(() => _servings--)
                                : null,
                            icon: const Icon(Icons.remove_rounded),
                          ),
                          Text(
                            '$_servings',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          IconButton(
                            tooltip: 'Más porciones',
                            onPressed: _servings < 12
                                ? () => setState(() => _servings++)
                                : null,
                            icon: const Icon(Icons.add_rounded),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Para $_servings ${_servings == 1 ? 'persona' : 'personas'}',
                  style: const TextStyle(color: Color(0xFF67665E)),
                ),
                const SizedBox(height: 14),
                ...recipe.ingredients.map(
                  (ingredient) => _IngredientRow(
                    ingredient: ingredient,
                    scale: _servings / recipe.servings,
                  ),
                ),
                const SizedBox(height: 34),
                Text(
                  'Preparación',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 14),
                ...recipe.steps.indexed.map(
                  (entry) =>
                      _StepPreview(number: entry.$1 + 1, instruction: entry.$2),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(18, 8, 18, 14),
        child: FilledButton.icon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => CookingModeScreen(recipe: recipe),
            ),
          ),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(58),
            backgroundColor: const Color(0xFF171713),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(19),
            ),
          ),
          icon: const Icon(Icons.play_arrow_rounded),
          label: const Text(
            'Empezar a cocinar',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.value, required this.label});

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, size: 22),
        const SizedBox(height: 8),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 3),
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF77756D),
            fontSize: 9,
            letterSpacing: 1,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _IngredientRow extends StatelessWidget {
  const _IngredientRow({required this.ingredient, required this.scale});

  final RecipeIngredient ingredient;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFE8E5DC)),
      ),
      child: Row(
        children: [
          Icon(
            ingredient.available
                ? Icons.check_circle_rounded
                : Icons.add_circle_outline_rounded,
            color: ingredient.available
                ? const Color(0xFF547D39)
                : const Color(0xFFC46B32),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              ingredient.name,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Text(
            ingredient.amountFor(scale),
            style: const TextStyle(color: Color(0xFF67665E)),
          ),
        ],
      ),
    );
  }
}

class _StepPreview extends StatelessWidget {
  const _StepPreview({required this.number, required this.instruction});

  final int number;
  final String instruction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: Color(0xFFDFFF64),
              shape: BoxShape.circle,
            ),
            child: Text(
              '$number',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(instruction, style: const TextStyle(height: 1.42)),
            ),
          ),
        ],
      ),
    );
  }
}
