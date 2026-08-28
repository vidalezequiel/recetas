import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/food_profile.dart';
import '../../services/food_profile_service.dart';
import '../../services/grocery_budget_service.dart';

const _ink = Color(0xFF171713);
const _cream = Color(0xFFF7F5EF);
const _accent = Color(0xFFDFFF64);

class FoodProfileScreen extends StatefulWidget {
  const FoodProfileScreen({super.key, this.firstRun = false, this.onCompleted});

  final bool firstRun;
  final VoidCallback? onCompleted;

  @override
  State<FoodProfileScreen> createState() => _FoodProfileScreenState();
}

class _FoodProfileScreenState extends State<FoodProfileScreen> {
  final _service = FoodProfileService();
  final _pageController = PageController();
  final _allergiesController = TextEditingController();
  final _notesController = TextEditingController();
  final _budgetController = TextEditingController();
  final Set<String> _goals = {};
  final Set<String> _diets = {};
  final Set<String> _conditions = {};
  String _budget = 'Moderado';
  bool _allowAiAnalysis = false;
  bool _loading = true;
  bool _saving = false;
  int _page = 0;
  GroceryBudgetStatus? _budgetStatus;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final profile = await _service.load();
    final budgetStatus = await GroceryBudgetService().status(profile);
    if (!mounted) return;
    setState(() {
      _goals.addAll(profile.goals);
      _diets.addAll(profile.diets);
      _conditions.addAll(profile.healthConditions);
      _allergiesController.text = profile.allergies.join(', ');
      _notesController.text = profile.medicalNotes;
      _budget = profile.budget;
      if (profile.monthlyBudgetArs > 0) {
        _budgetController.text = _formatThousandsDigits(
          profile.monthlyBudgetArs.round().toString(),
        );
      }
      _allowAiAnalysis = profile.allowAiAnalysis;
      _budgetStatus = budgetStatus;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    _allergiesController.dispose();
    _notesController.dispose();
    _budgetController.dispose();
    super.dispose();
  }

  void _next() {
    if (_page == 0 && _goals.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Elegí al menos una prioridad.')),
      );
      return;
    }
    if (_page < 2) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
    } else {
      _save();
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final monthlyBudget =
        double.tryParse(_budgetController.text.replaceAll('.', '').trim()) ?? 0;
    if (_budget != 'Libre' && monthlyBudget <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ingresá el presupuesto mensual para supermercado.'),
        ),
      );
      return;
    }
    setState(() => _saving = true);
    final allergies = _allergiesController.text
        .split(',')
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toSet()
        .toList();
    await _service.save(
      FoodProfile(
        goals: _goals.toList(),
        diets: _diets.toList(),
        healthConditions: _conditions.toList(),
        allergies: allergies,
        medicalNotes: _notesController.text.trim(),
        budget: _budget,
        monthlyBudgetArs: monthlyBudget,
        allowAiAnalysis: _allowAiAnalysis,
        completed: true,
      ),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (widget.onCompleted != null) {
      widget.onCompleted!();
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Perfil alimentario actualizado.')),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: _cream,
        body: Center(child: CircularProgressIndicator()),
      );
    }
    return Scaffold(
      backgroundColor: _cream,
      appBar: AppBar(
        automaticallyImplyLeading: !widget.firstRun,
        backgroundColor: _cream,
        title: Text(widget.firstRun ? 'Tu perfil alimentario' : 'Preferencias'),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 12),
              child: Row(
                children: List.generate(
                  3,
                  (index) => Expanded(
                    child: Container(
                      height: 5,
                      margin: EdgeInsets.only(right: index == 2 ? 0 : 7),
                      decoration: BoxDecoration(
                        color: index <= _page ? _ink : const Color(0xFFE1DED4),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (value) => setState(() => _page = value),
                children: [
                  _GoalsStep(selected: _goals, onChanged: _toggleGoal),
                  _HealthStep(
                    diets: _diets,
                    conditions: _conditions,
                    allergiesController: _allergiesController,
                    onDietChanged: _toggleDiet,
                    onConditionChanged: _toggleCondition,
                  ),
                  _CareStep(
                    budget: _budget,
                    budgetController: _budgetController,
                    budgetStatus: _budgetStatus,
                    allowAiAnalysis: _allowAiAnalysis,
                    notesController: _notesController,
                    onBudgetChanged: (value) => setState(() => _budget = value),
                    onAiChanged: (value) =>
                        setState(() => _allowAiAnalysis = value),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 10, 22, 16),
              child: Row(
                children: [
                  if (_page > 0)
                    IconButton.outlined(
                      tooltip: 'Volver',
                      onPressed: () => _pageController.previousPage(
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOut,
                      ),
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                  if (_page > 0) const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: _saving ? null : _next,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(56),
                        backgroundColor: _ink,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      child: _saving
                          ? const SizedBox.square(
                              dimension: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              _page == 2
                                  ? widget.firstRun
                                        ? 'Guardar y cargar mi despensa'
                                        : 'Guardar preferencias'
                                  : 'Continuar',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _toggleGoal(String value) => setState(
    () => _goals.contains(value) ? _goals.remove(value) : _goals.add(value),
  );
  void _toggleDiet(String value) => setState(
    () => _diets.contains(value) ? _diets.remove(value) : _diets.add(value),
  );
  void _toggleCondition(String value) => setState(
    () => _conditions.contains(value)
        ? _conditions.remove(value)
        : _conditions.add(value),
  );
}

class _GoalsStep extends StatelessWidget {
  const _GoalsStep({required this.selected, required this.onChanged});

  final Set<String> selected;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return _StepLayout(
      eyebrow: 'PASO 1 DE 3',
      title: '¿Qué querés\npriorizar?',
      subtitle: 'Podés elegir más de una opción. Esto guiará todos tus planes.',
      child: Wrap(
        spacing: 9,
        runSpacing: 9,
        children: foodGoalOptions
            .map(
              (goal) => FilterChip(
                label: Text(goal),
                selected: selected.contains(goal),
                onSelected: (_) => onChanged(goal),
                selectedColor: _accent,
                showCheckmark: false,
              ),
            )
            .toList(),
      ),
    );
  }
}

class _HealthStep extends StatelessWidget {
  const _HealthStep({
    required this.diets,
    required this.conditions,
    required this.allergiesController,
    required this.onDietChanged,
    required this.onConditionChanged,
  });

  final Set<String> diets;
  final Set<String> conditions;
  final TextEditingController allergiesController;
  final ValueChanged<String> onDietChanged;
  final ValueChanged<String> onConditionChanged;

  @override
  Widget build(BuildContext context) {
    return _StepLayout(
      eyebrow: 'PASO 2 DE 3',
      title: '¿Hay algo que\ndebamos cuidar?',
      subtitle:
          'Las alergias y restricciones tendrán prioridad sobre cualquier objetivo.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _FieldTitle('ALIMENTACIÓN'),
          Wrap(
            spacing: 8,
            runSpacing: 7,
            children: dietOptions
                .map(
                  (item) => FilterChip(
                    label: Text(item),
                    selected: diets.contains(item),
                    onSelected: (_) => onDietChanged(item),
                    selectedColor: _accent,
                    showCheckmark: false,
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 22),
          const _FieldTitle('CONDICIONES DE SALUD'),
          Wrap(
            spacing: 8,
            runSpacing: 7,
            children: healthConditionOptions
                .map(
                  (item) => FilterChip(
                    label: Text(item),
                    selected: conditions.contains(item),
                    onSelected: (_) => onConditionChanged(item),
                    selectedColor: const Color(0xFFFFE1C5),
                    showCheckmark: false,
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: allergiesController,
            decoration: const InputDecoration(
              labelText: 'Alergias u otras restricciones',
              hintText: 'Ej.: maní, mariscos, sin picante',
              helperText: 'Separalas con comas.',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Esta información ayuda a filtrar riesgos, pero no reemplaza una indicación médica.',
            style: TextStyle(color: Color(0xFF68665F), height: 1.35),
          ),
        ],
      ),
    );
  }
}

class _CareStep extends StatelessWidget {
  const _CareStep({
    required this.budget,
    required this.budgetController,
    required this.budgetStatus,
    required this.allowAiAnalysis,
    required this.notesController,
    required this.onBudgetChanged,
    required this.onAiChanged,
  });

  final String budget;
  final TextEditingController budgetController;
  final GroceryBudgetStatus? budgetStatus;
  final bool allowAiAnalysis;
  final TextEditingController notesController;
  final ValueChanged<String> onBudgetChanged;
  final ValueChanged<bool> onAiChanged;

  @override
  Widget build(BuildContext context) {
    return _StepLayout(
      eyebrow: 'PASO 3 DE 3',
      title: 'Últimos ajustes.',
      subtitle: 'Terminemos de personalizar tu experiencia.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _FieldTitle('PRESUPUESTO HABITUAL'),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'Bajo', label: Text('Bajo')),
              ButtonSegment(value: 'Moderado', label: Text('Moderado')),
              ButtonSegment(value: 'Libre', label: Text('Libre')),
            ],
            selected: {budget},
            showSelectedIcon: false,
            onSelectionChanged: (value) => onBudgetChanged(value.first),
          ),
          if (budget != 'Libre') ...[
            const SizedBox(height: 16),
            TextField(
              controller: budgetController,
              keyboardType: TextInputType.number,
              inputFormatters: const [_ThousandsSeparatorInputFormatter()],
              decoration: const InputDecoration(
                labelText: 'Presupuesto mensual para supermercado',
                hintText: '200.000',
                prefixText: r'$ ',
                suffixText: 'ARS',
                helperText:
                    'Cada compra registrada se descontará de este monto.',
                border: OutlineInputBorder(),
              ),
            ),
          ],
          if (budgetStatus != null && budgetStatus!.purchases.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: budgetStatus!.isExceeded
                    ? const Color(0xFFFFE0D2)
                    : const Color(0xFFEAF4DF),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(Icons.account_balance_wallet_outlined),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      budgetStatus!.isUnlimited
                          ? '${_formatArs(budgetStatus!.spent)} gastados este mes'
                          : '${_formatArs(budgetStatus!.spent)} gastados · ${_formatArs(budgetStatus!.remaining.abs())} ${budgetStatus!.remaining >= 0 ? 'disponibles' : 'excedidos'}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 22),
          TextField(
            controller: notesController,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Indicaciones profesionales u observaciones',
              hintText: 'Ej.: máximo de sodio indicado por mi nutricionista',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE4E0D6)),
            ),
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: allowAiAnalysis,
              onChanged: onAiChanged,
              title: const Text(
                'Personalización automática',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: const Text(
                'Usa tus objetivos y restricciones para adaptar recetas y planes. Podés desactivarlo cuando quieras.',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepLayout extends StatelessWidget {
  const _StepLayout({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String eyebrow;
  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
      children: [
        Text(
          eyebrow,
          style: const TextStyle(
            fontSize: 11,
            letterSpacing: 1.3,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 9),
        Text(
          title,
          style: const TextStyle(
            fontSize: 39,
            height: 1.03,
            letterSpacing: -1.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          subtitle,
          style: const TextStyle(color: Color(0xFF68665F), height: 1.4),
        ),
        const SizedBox(height: 26),
        child,
      ],
    );
  }
}

class _FieldTitle extends StatelessWidget {
  const _FieldTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          letterSpacing: 1.1,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

String _formatArs(double value) {
  final digits = value.round().toString();
  final buffer = StringBuffer(r'$ ');
  for (var index = 0; index < digits.length; index++) {
    if (index > 0 && (digits.length - index) % 3 == 0) buffer.write('.');
    buffer.write(digits[index]);
  }
  return buffer.toString();
}

class _ThousandsSeparatorInputFormatter extends TextInputFormatter {
  const _ThousandsSeparatorInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final formatted = _formatThousandsDigits(newValue.text);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

String _formatThousandsDigits(String value) {
  final digits = value.replaceAll(RegExp(r'\D'), '');
  if (digits.isEmpty) return '';
  final buffer = StringBuffer();
  for (var index = 0; index < digits.length; index++) {
    if (index > 0 && (digits.length - index) % 3 == 0) buffer.write('.');
    buffer.write(digits[index]);
  }
  return buffer.toString();
}
