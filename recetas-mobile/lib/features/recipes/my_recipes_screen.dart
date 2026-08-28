import 'package:flutter/material.dart';

import '../../models/personal_recipe.dart';
import '../../services/app_data_service.dart';
import '../../services/personal_recipe_service.dart';

const _ink = Color(0xFF171713);
const _cream = Color(0xFFF7F5EF);
const _accent = Color(0xFFDFFF64);

class MyRecipesScreen extends StatefulWidget {
  const MyRecipesScreen({super.key});

  @override
  State<MyRecipesScreen> createState() => _MyRecipesScreenState();
}

class _MyRecipesScreenState extends State<MyRecipesScreen> {
  final _service = PersonalRecipeService();
  List<PersonalRecipe> _recipes = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final recipes = await _service.load();
    if (!mounted) return;
    setState(() {
      _recipes = recipes;
      _loading = false;
    });
  }

  Future<void> _create() async {
    final recipe = await Navigator.of(context).push<PersonalRecipe>(
      MaterialPageRoute(builder: (_) => const CreateRecipeScreen()),
    );
    if (recipe == null) return;
    final updated = [recipe, ..._recipes];
    await _service.save(updated);
    if (!mounted) return;
    setState(() => _recipes = updated);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          recipe.shared
              ? 'Receta enviada al panel para revisión.'
              : 'Receta guardada solo en tu teléfono.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cream,
      appBar: AppBar(backgroundColor: _cream, title: const Text('Mis recetas')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _create,
        backgroundColor: _accent,
        foregroundColor: _ink,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Crear receta'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _recipes.isEmpty
          ? _EmptyRecipes(onCreate: _create)
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 110),
              itemCount: _recipes.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final recipe = _recipes[index];
                return Card(
                  elevation: 0,
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                recipe.title,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            Chip(
                              avatar: Icon(
                                recipe.shared
                                    ? Icons.hourglass_top_rounded
                                    : Icons.lock_outline_rounded,
                                size: 16,
                              ),
                              label: Text(
                                recipe.shared ? 'En revisión' : 'Privada',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 7),
                        Text(
                          '${recipe.category} · ${recipe.minutes} min · ${recipe.servings} porciones',
                          style: TextStyle(color: Colors.grey.shade700),
                        ),
                        if (recipe.description.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(recipe.description),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class _EmptyRecipes extends StatelessWidget {
  const _EmptyRecipes({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.menu_book_rounded, size: 60),
            const SizedBox(height: 18),
            const Text(
              'Tu recetario empieza acá',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 23, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            const Text(
              'Guardá una receta para vos o compartila con la comunidad.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 22),
            FilledButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Crear mi primera receta'),
            ),
          ],
        ),
      ),
    );
  }
}

class CreateRecipeScreen extends StatefulWidget {
  const CreateRecipeScreen({super.key});

  @override
  State<CreateRecipeScreen> createState() => _CreateRecipeScreenState();
}

class _CreateRecipeScreenState extends State<CreateRecipeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _category = TextEditingController(text: 'Casera');
  final _minutes = TextEditingController(text: '30');
  final _servings = TextEditingController(text: '2');
  final _service = PersonalRecipeService();
  final List<_IngredientDraft> _ingredients = [_IngredientDraft()];
  final List<TextEditingController> _steps = [TextEditingController()];
  bool _share = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadHouseholdSize();
  }

  Future<void> _loadHouseholdSize() async {
    final size = await AppDataService().householdSize();
    if (mounted) _servings.text = size.toString();
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _category.dispose();
    _minutes.dispose();
    _servings.dispose();
    for (final ingredient in _ingredients) {
      ingredient.dispose();
    }
    for (final step in _steps) {
      step.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_ingredients.every((item) => item.name.text.trim().isEmpty)) {
      _showError('Agregá al menos un ingrediente.');
      return;
    }
    if (_steps.every((step) => step.text.trim().isEmpty)) {
      _showError('Agregá al menos un paso.');
      return;
    }

    setState(() => _saving = true);
    final recipe = PersonalRecipe(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: _title.text.trim(),
      description: _description.text.trim(),
      category: _category.text.trim(),
      minutes: int.tryParse(_minutes.text) ?? 30,
      servings: int.tryParse(_servings.text) ?? 2,
      ingredients: _ingredients
          .where((item) => item.name.text.trim().isNotEmpty)
          .map(
            (item) => PersonalIngredient(
              name: item.name.text.trim(),
              quantity: double.tryParse(
                item.quantity.text.replaceAll(',', '.'),
              ),
              unit: item.unit.text.trim(),
            ),
          )
          .toList(),
      steps: _steps
          .map((step) => step.text.trim())
          .where((step) => step.isNotEmpty)
          .toList(),
      shared: _share,
    );

    try {
      if (_share) await _service.submitForReview(recipe);
      if (!mounted) return;
      Navigator.of(context).pop(recipe);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      _showError(
        'No pudimos enviarla. Revisá que la API local esté encendida e intentá otra vez.',
      );
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cream,
      appBar: AppBar(
        backgroundColor: _cream,
        title: const Text('Nueva receta'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
          children: [
            const Text(
              'Contanos qué cocinás',
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: _title,
              decoration: const InputDecoration(
                labelText: 'Nombre de la receta',
              ),
              validator: (value) =>
                  (value?.trim().isEmpty ?? true) ? 'Ingresá un nombre' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _description,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Descripción (opcional)',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _category,
              decoration: const InputDecoration(labelText: 'Categoría'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _minutes,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Minutos'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _servings,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Porciones'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 28),
            _SectionTitle(
              title: 'Ingredientes',
              onAdd: () => setState(() => _ingredients.add(_IngredientDraft())),
            ),
            const SizedBox(height: 10),
            ...List.generate(_ingredients.length, (index) {
              final item = _ingredients[index];
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 68,
                      child: TextFormField(
                        controller: item.quantity,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(labelText: 'Cant.'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 72,
                      child: TextFormField(
                        controller: item.unit,
                        decoration: const InputDecoration(labelText: 'Unidad'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextFormField(
                        controller: item.name,
                        decoration: const InputDecoration(
                          labelText: 'Ingrediente',
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Quitar',
                      onPressed: _ingredients.length == 1
                          ? null
                          : () => setState(() {
                              _ingredients.removeAt(index).dispose();
                            }),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 20),
            _SectionTitle(
              title: 'Preparación',
              onAdd: () => setState(() => _steps.add(TextEditingController())),
            ),
            const SizedBox(height: 10),
            ...List.generate(_steps.length, (index) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 15,
                      backgroundColor: _ink,
                      foregroundColor: Colors.white,
                      child: Text('${index + 1}'),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _steps[index],
                        minLines: 2,
                        maxLines: 4,
                        decoration: const InputDecoration(
                          hintText: 'Describí este paso…',
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Quitar',
                      onPressed: _steps.length == 1
                          ? null
                          : () => setState(() {
                              _steps.removeAt(index).dispose();
                            }),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 22),
            const Text(
              '¿Quién puede verla?',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(
                  value: false,
                  icon: Icon(Icons.lock_outline_rounded),
                  label: Text('Solo yo'),
                ),
                ButtonSegment(
                  value: true,
                  icon: Icon(Icons.people_outline_rounded),
                  label: Text('Compartir'),
                ),
              ],
              selected: {_share},
              onSelectionChanged: (value) =>
                  setState(() => _share = value.first),
            ),
            const SizedBox(height: 10),
            Text(
              _share
                  ? 'Se enviará al panel como borrador antes de publicarse.'
                  : 'Quedará guardada únicamente en este teléfono.',
              style: TextStyle(color: Colors.grey.shade700),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(_share ? Icons.send_rounded : Icons.save_rounded),
              label: Text(_share ? 'Enviar para revisión' : 'Guardar receta'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.onAdd});

  final String title;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
        ),
        TextButton.icon(
          onPressed: onAdd,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Agregar'),
        ),
      ],
    );
  }
}

class _IngredientDraft {
  final quantity = TextEditingController();
  final unit = TextEditingController();
  final name = TextEditingController();

  void dispose() {
    quantity.dispose();
    unit.dispose();
    name.dispose();
  }
}
