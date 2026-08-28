import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'features/menu/menu_screen.dart';
import 'features/onboarding/food_profile_screen.dart';
import 'features/recipes/recipe_detail_screen.dart';
import 'features/shell/app_sections.dart';
import 'models/recipe.dart';
import 'services/app_data_service.dart';
import 'services/food_profile_service.dart';
import 'services/recipe_api.dart';

void main() => runApp(const RecetasApp());

class RecetasApp extends StatelessWidget {
  const RecetasApp({super.key});

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF171713);
    const cream = Color(0xFFF7F5EF);
    const accent = Color(0xFFDFFF64);

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Recetas',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: cream,
        colorScheme: ColorScheme.fromSeed(
          seedColor: accent,
          brightness: Brightness.light,
          surface: cream,
          onSurface: ink,
        ),
        textTheme: const TextTheme(
          displaySmall: TextStyle(
            color: ink,
            fontSize: 42,
            height: 1.02,
            fontWeight: FontWeight.w700,
            letterSpacing: -1.8,
          ),
          titleLarge: TextStyle(
            color: ink,
            fontSize: 23,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
          ),
          bodyLarge: TextStyle(color: Color(0xFF5E5D55), height: 1.45),
        ),
      ),
      home: const AppLaunchGate(),
    );
  }
}

class AppLaunchGate extends StatefulWidget {
  const AppLaunchGate({super.key});

  @override
  State<AppLaunchGate> createState() => _AppLaunchGateState();
}

class _AppLaunchGateState extends State<AppLaunchGate> {
  bool? _profileCompleted;
  bool _openPantry = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final profile = await FoodProfileService().load();
    if (mounted) setState(() => _profileCompleted = profile.completed);
  }

  @override
  Widget build(BuildContext context) {
    if (_profileCompleted == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!_profileCompleted!) {
      return FoodProfileScreen(
        firstRun: true,
        onCompleted: () => setState(() {
          _profileCompleted = true;
          _openPantry = true;
        }),
      );
    }
    return HomeScreen(initialIndex: _openPantry ? 3 : 0);
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.initialIndex = 0});

  final int initialIndex;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late int _selectedIndex = widget.initialIndex;
  int _planRevision = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          SafeArea(
            bottom: false,
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
                  sliver: SliverList.list(
                    children: [
                      const _Header(),
                      const SizedBox(height: 24),
                      _HomePlanOverview(
                        onOpenShopping: () =>
                            setState(() => _selectedIndex = 2),
                        onPlanChanged: () => setState(() => _planRevision++),
                      ),
                      const SizedBox(height: 34),
                      const _SectionTitle(title: 'Próxima receta del día'),
                      const SizedBox(height: 16),
                      _NextRecipeCard(
                        key: ValueKey('next-recipe-$_planRevision'),
                      ),
                      const SizedBox(height: 34),
                      _HomeCalendarSection(
                        key: ValueKey('home-calendar-$_planRevision'),
                      ),
                      const SizedBox(height: 34),
                      const _SectionTitle(title: 'Resolvelo rápido'),
                      const SizedBox(height: 14),
                      const _QuickIdeas(),
                      const SizedBox(height: 110),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const DiscoverScreen(),
          const ShoppingListScreen(),
          const PantryScreen(),
          const MenuScreen(),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'assistant-fab',
        tooltip: 'Abrir chat de cocina',
        backgroundColor: const Color(0xFFDFFF64),
        foregroundColor: const Color(0xFF171713),
        elevation: 7,
        shape: const CircleBorder(),
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const AssistantChatScreen()),
        ),
        child: const Icon(Icons.chat_bubble_rounded, size: 27),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      bottomNavigationBar: NavigationBar(
        height: 76,
        backgroundColor: Colors.white,
        indicatorColor: const Color(0xFFDFFF64),
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Inicio',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book_rounded),
            label: 'Recetas',
          ),
          NavigationDestination(
            icon: Icon(Icons.shopping_cart_outlined),
            selectedIcon: Icon(Icons.shopping_cart_rounded),
            label: 'Compras',
          ),
          NavigationDestination(
            icon: Icon(Icons.kitchen_outlined),
            label: 'Despensa',
          ),
          NavigationDestination(icon: Icon(Icons.menu_rounded), label: 'Menú'),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: const BoxDecoration(
            color: Color(0xFF171713),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.restaurant_rounded,
            color: Color(0xFFDFFF64),
            size: 21,
          ),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'HOLA, EZE',
                style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 1.4,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Recetas',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
        IconButton.filledTonal(
          onPressed: () {},
          icon: const Icon(Icons.notifications_none_rounded),
        ),
      ],
    );
  }
}

class _HomePlanOverview extends StatefulWidget {
  const _HomePlanOverview({
    required this.onOpenShopping,
    required this.onPlanChanged,
  });

  final VoidCallback onOpenShopping;
  final VoidCallback onPlanChanged;

  @override
  State<_HomePlanOverview> createState() => _HomePlanOverviewState();
}

class _HomePlanOverviewState extends State<_HomePlanOverview> {
  static const _mealMoments = [
    'Desayuno',
    'Colación de mañana',
    'Almuerzo',
    'Media tarde',
    'Colación de tarde',
    'Cena',
  ];
  List<({String moment, String? title})> _todayPlan = [];
  bool _loading = true;
  bool _hasPlan = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final preferences = await SharedPreferences.getInstance();
    final today = DateTime.now();
    final dateKey =
        '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    final slots = _readSlots(
      preferences.getString('meal_plan_slots_v1'),
      dateKey,
    );
    final meals = _readMeals(preferences.getString('meal_plan_v1'), dateKey);
    final hasPlan = _hasStoredPlan(
      preferences.getString('meal_plan_slots_v1'),
      preferences.getString('meal_plan_v1'),
    );
    final plan = <({String moment, String? title})>[];
    final includedMeals = <int>{};

    for (final moment in _mealMoments) {
      final mealIndex = meals.indexWhere(
        (meal) => _normalizeMoment(meal.$1) == moment,
      );
      if (mealIndex >= 0) {
        includedMeals.add(mealIndex);
        plan.add((moment: moment, title: meals[mealIndex].$2));
      } else if (slots.contains(moment)) {
        plan.add((moment: moment, title: null));
      }
    }
    for (final entry in meals.indexed) {
      if (!includedMeals.contains(entry.$1)) {
        plan.add((moment: _normalizeMoment(entry.$2.$1), title: entry.$2.$2));
      }
    }
    if (!mounted) return;
    setState(() {
      _todayPlan = plan;
      _hasPlan = hasPlan;
      _loading = false;
    });
  }

  bool _hasStoredPlan(String? encodedSlots, String? encodedMeals) {
    for (final encoded in [encodedSlots, encodedMeals]) {
      if (encoded == null) continue;
      try {
        final data = jsonDecode(encoded) as Map<String, dynamic>;
        if (data.values.any((value) => value is List && value.isNotEmpty)) {
          return true;
        }
      } on Object {
        continue;
      }
    }
    return false;
  }

  List<String> _readSlots(String? encoded, String dateKey) {
    if (encoded == null) return const [];
    try {
      final data = jsonDecode(encoded) as Map<String, dynamic>;
      return (data[dateKey] as List<dynamic>? ?? const [])
          .map((slot) => _normalizeMoment(slot as String))
          .toList();
    } on FormatException {
      return const [];
    }
  }

  List<(String, String)> _readMeals(String? encoded, String dateKey) {
    if (encoded == null) return const [];
    try {
      final data = jsonDecode(encoded) as Map<String, dynamic>;
      return (data[dateKey] as List<dynamic>? ?? const []).map((meal) {
        final value = meal as Map<String, dynamic>;
        return (
          value['type'] as String? ?? 'Cena',
          value['title'] as String? ?? '',
        );
      }).toList();
    } on FormatException {
      return const [];
    }
  }

  String _normalizeMoment(String value) =>
      value == 'Merienda' ? 'Media tarde' : value;

  Future<void> _openPlan() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const _PlanPage()));
    await _load();
    if (mounted) widget.onPlanChanged();
  }

  Future<void> _editTodayMeal(({String moment, String? title}) item) async {
    final controller = TextEditingController(text: item.title ?? '');
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          item.title == null
              ? 'Elegir ${item.moment.toLowerCase()}'
              : 'Cambiar ${item.moment.toLowerCase()}',
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: '¿Qué vas a cocinar?',
            helperText: 'Escribí el nombre de la receta que querés usar.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              final value = controller.text.trim();
              if (value.isNotEmpty) Navigator.pop(dialogContext, value);
            },
            child: const Text('Guardar cambio'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result == null) return;

    final preferences = await SharedPreferences.getInstance();
    final encoded = preferences.getString('meal_plan_v1');
    var plan = <String, dynamic>{};
    if (encoded != null) {
      try {
        plan = Map<String, dynamic>.from(
          jsonDecode(encoded) as Map<String, dynamic>,
        );
      } on Object {
        plan = <String, dynamic>{};
      }
    }
    final dateKey = _planDateKey(DateTime.now());
    final meals = List<dynamic>.from(plan[dateKey] as List<dynamic>? ?? []);
    final index = meals.indexWhere((raw) {
      final meal = raw as Map<String, dynamic>;
      return _normalizeMoment(meal['type'] as String? ?? '') == item.moment;
    });
    final updated = <String, String>{'type': item.moment, 'title': result};
    if (index < 0) {
      meals.add(updated);
    } else {
      meals[index] = updated;
    }
    plan[dateKey] = meals;
    await preferences.setString('meal_plan_v1', jsonEncode(plan));
    await _load();
    if (!mounted) return;
    widget.onPlanChanged();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('${item.moment} actualizado.')));
  }

  Future<void> _openPlanningWizard() async {
    final destination = await Navigator.of(context)
        .push<_PlanWizardDestination>(
          MaterialPageRoute<_PlanWizardDestination>(
            builder: (_) => _PlanWizardScreen(modifying: _hasPlan),
          ),
        );
    await _load();
    if (!mounted) return;
    widget.onPlanChanged();
    if (destination == _PlanWizardDestination.shopping) {
      widget.onOpenShopping();
    } else if (destination == _PlanWizardDestination.calendar) {
      await Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const _PlanPage()));
      await _load();
      if (mounted) widget.onPlanChanged();
    }
  }

  Future<void> _deletePlan() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Borrar el plan alimentario?'),
        content: const Text(
          'Se eliminarán todas las recetas y comidas planificadas. Esta acción no afecta tu despensa ni tu lista de compras.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF9D352F),
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.delete_outline_rounded),
            label: const Text('Borrar plan'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final preferences = await SharedPreferences.getInstance();
    await Future.wait([
      preferences.remove('meal_plan_v1'),
      preferences.remove('meal_plan_slots_v1'),
      preferences.remove('meal_plan_setup_v1'),
    ]);
    await _load();
    if (!mounted) return;
    widget.onPlanChanged();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Plan alimentario eliminado.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: const Color(0xFFE8E5DC)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CircleAvatar(
                backgroundColor: Color(0xFFDFFF64),
                foregroundColor: Color(0xFF171713),
                child: Icon(Icons.calendar_month_rounded),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'PLAN ALIMENTARIO',
                      style: TextStyle(
                        fontSize: 11,
                        letterSpacing: 1.2,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      _hasPlan
                          ? 'Tu plan está en marcha'
                          : 'Organizá desde acá',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Abrir planificador',
                onPressed: _hasPlan ? _openPlan : _openPlanningWizard,
                icon: const Icon(Icons.arrow_forward_rounded),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_loading)
            const LinearProgressIndicator()
          else if (_todayPlan.isEmpty)
            const Text(
              'Elegí mes, semana o día. Revisaremos presupuesto, despensa y lo que falte comprar.',
              style: TextStyle(color: Color(0xFF68675F)),
            )
          else
            ..._todayPlan.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  onTap: () => _editTodayMeal(item),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        Icon(
                          item.title == null
                              ? Icons.radio_button_unchecked_rounded
                              : Icons.check_circle_rounded,
                          size: 19,
                          color: item.title == null
                              ? const Color(0xFF8A887F)
                              : const Color(0xFF587A4E),
                        ),
                        const SizedBox(width: 9),
                        SizedBox(
                          width: 86,
                          child: Text(
                            item.moment,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            item.title ?? 'Elegir receta',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: item.title == null
                                  ? const Color(0xFF77756D)
                                  : const Color(0xFF171713),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          item.title == null
                              ? Icons.add_circle_outline_rounded
                              : Icons.edit_outlined,
                          size: 19,
                          color: const Color(0xFF587A4E),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _openPlanningWizard,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              backgroundColor: const Color(0xFF171713),
              foregroundColor: Colors.white,
            ),
            icon: Icon(
              _hasPlan
                  ? Icons.edit_calendar_rounded
                  : Icons.calendar_month_rounded,
            ),
            label: Text(
              _hasPlan ? 'Modificar plan' : 'Planificar mes, semana o día',
            ),
          ),
          if (_hasPlan) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextButton.icon(
                    onPressed: _openPlan,
                    icon: const Icon(Icons.calendar_month_outlined),
                    label: const Text('Ver calendario'),
                  ),
                ),
                Expanded(
                  child: TextButton.icon(
                    onPressed: _deletePlan,
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFF9D352F),
                    ),
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: const Text('Borrar plan'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _PlanPage extends StatelessWidget {
  const _PlanPage({this.initialView = 'month'});

  final String initialView;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F5EF),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF7F5EF),
        title: const Text('Plan alimentario'),
      ),
      body: PlanScreen(initialView: initialView),
    );
  }
}

class _NextRecipeCard extends StatefulWidget {
  const _NextRecipeCard({super.key});

  @override
  State<_NextRecipeCard> createState() => _NextRecipeCardState();
}

class _NextRecipeCardState extends State<_NextRecipeCard> {
  static const _momentOrder = [
    'Desayuno',
    'Colación de mañana',
    'Almuerzo',
    'Media tarde',
    'Colación de tarde',
    'Cena',
  ];

  String? _title;
  String? _moment;
  bool _hasMealsToday = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final preferences = await SharedPreferences.getInstance();
    final encoded = preferences.getString('meal_plan_v1');
    final candidates = <(String, String)>[];
    if (encoded != null) {
      try {
        final data = jsonDecode(encoded) as Map<String, dynamic>;
        final meals = data[_planDateKey(DateTime.now())] as List<dynamic>?;
        for (final meal in meals ?? const <dynamic>[]) {
          final value = meal as Map<String, dynamic>;
          final title = (value['title'] as String? ?? '').trim();
          if (title.isNotEmpty) {
            candidates.add((
              _normalizeHomeMoment(value['type'] as String? ?? 'Cena'),
              title,
            ));
          }
        }
      } on Object {
        // A corrupt local entry should render the safe empty state.
      }
    }
    candidates.sort((a, b) {
      final first = _momentOrder.indexOf(a.$1);
      final second = _momentOrder.indexOf(b.$1);
      return (first < 0 ? 99 : first).compareTo(second < 0 ? 99 : second);
    });
    final now = DateTime.now();
    final currentMinute = now.hour * 60 + now.minute;
    final upcoming = candidates.where(
      (candidate) => _homeMomentMinute(candidate.$1) >= currentMinute,
    );
    final next = upcoming.isEmpty ? null : upcoming.first;
    if (!mounted) return;
    setState(() {
      _moment = next?.$1;
      _title = next?.$2;
      _hasMealsToday = candidates.isNotEmpty;
      _loading = false;
    });
  }

  Future<void> _openDay() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const _PlanPage(initialView: 'day'),
      ),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF171713),
        borderRadius: BorderRadius.circular(26),
        boxShadow: const [
          BoxShadow(
            color: Color(0x21171713),
            blurRadius: 24,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: _loading
          ? const LinearProgressIndicator(color: Color(0xFFDFFF64))
          : Row(
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: const Color(0xFFDFFF64),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Icon(
                    _title == null
                        ? Icons.add_rounded
                        : Icons.restaurant_menu_rounded,
                    color: const Color(0xFF171713),
                    size: 34,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _moment?.toUpperCase() ??
                            (_hasMealsToday
                                ? 'PLAN DE HOY COMPLETADO'
                                : 'SIN RECETA ASIGNADA'),
                        style: const TextStyle(
                          color: Color(0xFFDFFF64),
                          fontSize: 10,
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        _title ??
                            (_hasMealsToday
                                ? 'No quedan comidas pendientes'
                                : 'Completá el plan de hoy'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          height: 1.1,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      InkWell(
                        onTap: _openDay,
                        child: Text(
                          _title == null && !_hasMealsToday
                              ? 'Elegir receta  →'
                              : 'Ver en el calendario  →',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _HomeCalendarSection extends StatefulWidget {
  const _HomeCalendarSection({super.key});

  @override
  State<_HomeCalendarSection> createState() => _HomeCalendarSectionState();
}

class _HomeCalendarSectionState extends State<_HomeCalendarSection> {
  String _view = 'day';
  Map<String, List<Map<String, dynamic>>> _meals = {};
  Map<String, List<String>> _slots = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final preferences = await SharedPreferences.getInstance();
    final meals = _decodeHomeMeals(preferences.getString('meal_plan_v1'));
    final slots = _decodeHomeSlots(preferences.getString('meal_plan_slots_v1'));
    if (!mounted) return;
    setState(() {
      _meals = meals;
      _slots = slots;
    });
  }

  Future<void> _openCalendar() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => _PlanPage(initialView: _view)),
    );
    await _load();
  }

  int _entryCount(DateTime date) {
    final key = _planDateKey(date);
    return (_meals[key]?.length ?? 0) + (_slots[key]?.length ?? 0);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle(title: 'Calendario'),
        const SizedBox(height: 6),
        const Text(
          'Mirá las recetas organizadas por día, semana o mes.',
          style: TextStyle(color: Color(0xFF68675F)),
        ),
        const SizedBox(height: 16),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(
              value: 'day',
              icon: Icon(Icons.view_day_outlined),
              label: Text('Día'),
            ),
            ButtonSegment(
              value: 'week',
              icon: Icon(Icons.view_week_outlined),
              label: Text('Semana'),
            ),
            ButtonSegment(
              value: 'month',
              icon: Icon(Icons.calendar_month_outlined),
              label: Text('Mes'),
            ),
          ],
          selected: {_view},
          showSelectedIcon: false,
          onSelectionChanged: (selection) =>
              setState(() => _view = selection.first),
        ),
        const SizedBox(height: 14),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: Container(
            key: ValueKey(_view),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xFFE8E5DC)),
            ),
            child: switch (_view) {
              'week' => _buildWeek(),
              'month' => _buildMonth(),
              _ => _buildDay(),
            },
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _openCalendar,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(50),
            foregroundColor: const Color(0xFF171713),
            side: const BorderSide(color: Color(0xFFBDB9AE)),
          ),
          icon: const Icon(Icons.open_in_new_rounded),
          label: Text(
            'Ver recetas ${switch (_view) {
              'week' => 'de la semana',
              'month' => 'del mes',
              _ => 'del día',
            }}',
          ),
        ),
      ],
    );
  }

  Widget _buildDay() {
    final now = DateTime.now();
    final key = _planDateKey(now);
    final meals = _meals[key] ?? const [];
    final slots = _slots[key] ?? const [];
    final rows = <(String, String?)>[];
    final included = <String>{};
    for (final meal in meals) {
      final moment = _normalizeHomeMoment(meal['type'] as String? ?? 'Cena');
      included.add(moment);
      rows.add((moment, meal['title'] as String?));
    }
    for (final slot in slots) {
      final moment = _normalizeHomeMoment(slot);
      if (!included.contains(moment)) rows.add((moment, null));
    }
    rows.sort(
      (a, b) => _homeMomentIndex(a.$1).compareTo(_homeMomentIndex(b.$1)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'HOY · ${now.day} DE ${_homeMonthName(now.month).toUpperCase()}',
          style: const TextStyle(
            fontSize: 11,
            letterSpacing: 1.1,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 14),
        if (rows.isEmpty)
          const Text(
            'No hay recetas planificadas para hoy.',
            style: TextStyle(color: Color(0xFF68675F)),
          )
        else
          ...rows
              .take(4)
              .map(
                (row) => Padding(
                  padding: const EdgeInsets.only(bottom: 11),
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: Color(0xFFDFFF64),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 82,
                        child: Text(
                          row.$1,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          row.$2 ?? 'Elegir receta',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: row.$2 == null
                                ? const Color(0xFF77756D)
                                : const Color(0xFF171713),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ],
    );
  }

  Widget _buildWeek() {
    final now = DateTime.now();
    final start = now.subtract(Duration(days: now.weekday - 1));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'ESTA SEMANA',
          style: TextStyle(
            fontSize: 11,
            letterSpacing: 1.1,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: List.generate(7, (index) {
            final date = start.add(Duration(days: index));
            final isToday = date.day == now.day && date.month == now.month;
            final count = _entryCount(date);
            return Expanded(
              child: Container(
                margin: EdgeInsets.only(right: index == 6 ? 0 : 4),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: isToday
                      ? const Color(0xFFDFFF64)
                      : const Color(0xFFF7F5EF),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    Text(
                      const ['L', 'M', 'X', 'J', 'V', 'S', 'D'][index],
                      style: const TextStyle(fontSize: 10),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${date.day}',
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '$count',
                      style: const TextStyle(
                        fontSize: 10,
                        color: Color(0xFF68675F),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _buildMonth() {
    final now = DateTime.now();
    final first = DateTime(now.year, now.month);
    final leading = first.weekday - 1;
    final days = DateTime(now.year, now.month + 1, 0).day;
    final cells = leading + days;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${_homeMonthName(now.month).toUpperCase()} ${now.year}',
          style: const TextStyle(
            fontSize: 11,
            letterSpacing: 1.1,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: ['L', 'M', 'X', 'J', 'V', 'S', 'D']
              .map(
                (day) => Expanded(
                  child: Center(
                    child: Text(day, style: const TextStyle(fontSize: 10)),
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 6),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisExtent: 36,
          ),
          itemCount: ((cells + 6) ~/ 7) * 7,
          itemBuilder: (context, index) {
            final day = index - leading + 1;
            if (day < 1 || day > days) return const SizedBox.shrink();
            final date = DateTime(now.year, now.month, day);
            final isToday = day == now.day;
            final hasEntries = _entryCount(date) > 0;
            return Center(
              child: Container(
                width: 31,
                height: 31,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isToday ? const Color(0xFFDFFF64) : null,
                  borderRadius: BorderRadius.circular(10),
                  border: hasEntries && !isToday
                      ? Border.all(color: const Color(0xFF667D35))
                      : null,
                ),
                child: Text(
                  '$day',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isToday || hasEntries
                        ? FontWeight.w900
                        : FontWeight.w400,
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

Map<String, List<Map<String, dynamic>>> _decodeHomeMeals(String? encoded) {
  if (encoded == null) return {};
  try {
    final data = jsonDecode(encoded) as Map<String, dynamic>;
    return data.map(
      (date, meals) => MapEntry(
        date,
        (meals as List<dynamic>)
            .map((meal) => Map<String, dynamic>.from(meal as Map))
            .toList(),
      ),
    );
  } on Object {
    return {};
  }
}

Map<String, List<String>> _decodeHomeSlots(String? encoded) {
  if (encoded == null) return {};
  try {
    final data = jsonDecode(encoded) as Map<String, dynamic>;
    return data.map(
      (date, slots) => MapEntry(
        date,
        (slots as List<dynamic>).map((slot) => slot as String).toList(),
      ),
    );
  } on Object {
    return {};
  }
}

String _normalizeHomeMoment(String value) =>
    value == 'Merienda' ? 'Media tarde' : value;

int _homeMomentIndex(String moment) {
  const moments = [
    'Desayuno',
    'Colación de mañana',
    'Almuerzo',
    'Media tarde',
    'Colación de tarde',
    'Cena',
  ];
  final index = moments.indexOf(moment);
  return index < 0 ? 99 : index;
}

int _homeMomentMinute(String moment) => switch (moment) {
  'Desayuno' => 8 * 60,
  'Colación de mañana' => 11 * 60,
  'Almuerzo' => 13 * 60,
  'Media tarde' => 17 * 60,
  'Colación de tarde' => 19 * 60,
  'Cena' => 21 * 60,
  _ => 24 * 60,
};

String _homeMonthName(int month) => const [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
][month - 1];

enum _PlanWizardDestination { calendar, shopping }

enum _PlanPeriod { day, week, month }

class _PlanWizardScreen extends StatefulWidget {
  const _PlanWizardScreen({required this.modifying});

  final bool modifying;

  @override
  State<_PlanWizardScreen> createState() => _PlanWizardScreenState();
}

class _PlanWizardScreenState extends State<_PlanWizardScreen> {
  static const _moments = [
    'Desayuno',
    'Colación de mañana',
    'Almuerzo',
    'Media tarde',
    'Colación de tarde',
    'Cena',
  ];
  static const _categoryByMoment = {
    'Desayuno': 'Desayuno de Campeones',
    'Colación de mañana': 'Menos calorías',
    'Almuerzo': 'Platos principales',
    'Media tarde': 'Recetas dulces',
    'Colación de tarde': 'Tapas y Snacks',
    'Cena': 'Platos principales',
  };

  final _budgetController = TextEditingController();
  final Set<String> _selectedMoments = {'Almuerzo', 'Cena'};
  _PlanPeriod _period = _PlanPeriod.week;
  int _step = 0;
  bool _automatic = true;
  bool _loading = true;
  bool _generating = false;
  bool _finished = false;
  bool _catalogWarning = false;
  double _monthlyBudget = 0;
  List<String> _pantry = [];
  List<String> _missingIngredients = [];
  int _generatedMeals = 0;

  @override
  void initState() {
    super.initState();
    _loadContext();
  }

  @override
  void dispose() {
    _budgetController.dispose();
    super.dispose();
  }

  Future<void> _loadContext() async {
    final preferences = await SharedPreferences.getInstance();
    final profile = await FoodProfileService().load();
    final pantry = <String>[];
    final encodedPantry = preferences.getString('pantry_items_v1');
    if (encodedPantry != null) {
      try {
        pantry.addAll(
          (jsonDecode(encodedPantry) as List<dynamic>)
              .map((item) => (item as Map<String, dynamic>)['name'] as String?)
              .whereType<String>(),
        );
      } on Object {
        // Si el dato local está incompleto, el flujo continúa con despensa vacía.
      }
    }
    if (widget.modifying) {
      final encodedSetup = preferences.getString('meal_plan_setup_v1');
      if (encodedSetup != null) {
        try {
          final setup = jsonDecode(encodedSetup) as Map<String, dynamic>;
          _period = _PlanPeriod.values.firstWhere(
            (value) => value.name == setup['period'],
            orElse: () => _PlanPeriod.week,
          );
          _automatic = setup['automatic'] as bool? ?? true;
          _selectedMoments
            ..clear()
            ..addAll(
              (setup['moments'] as List<dynamic>? ?? const []).cast<String>(),
            );
          final savedBudget = (setup['period_budget_ars'] as num?)?.toDouble();
          if (savedBudget != null && savedBudget > 0) {
            _budgetController.text = _formatPlanDigits(savedBudget.round());
          }
        } on Object {
          // La configuración anterior no bloquea una nueva planificación.
        }
      }
    }
    _monthlyBudget = profile.monthlyBudgetArs;
    if (_budgetController.text.isEmpty && _monthlyBudget > 0) {
      final suggested = _monthlyBudget * _periodDays / 30;
      _budgetController.text = _formatPlanDigits(suggested.round());
    }
    if (!mounted) return;
    setState(() {
      _pantry = pantry;
      _loading = false;
    });
  }

  int get _periodDays => switch (_period) {
    _PlanPeriod.day => 1,
    _PlanPeriod.week => 7,
    _PlanPeriod.month => DateTime(
      DateTime.now().year,
      DateTime.now().month + 1,
      0,
    ).day,
  };

  String get _periodLabel => switch (_period) {
    _PlanPeriod.day => 'día',
    _PlanPeriod.week => 'semana',
    _PlanPeriod.month => 'mes',
  };

  double get _periodBudget =>
      double.tryParse(_budgetController.text.replaceAll('.', '')) ?? 0;

  void _setPeriod(_PlanPeriod value) {
    setState(() {
      _period = value;
      if (_monthlyBudget > 0) {
        final suggested = _monthlyBudget * _periodDays / 30;
        _budgetController.text = _formatPlanDigits(suggested.round());
      }
    });
  }

  void _next() {
    if (_step == 1 && _selectedMoments.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Elegí al menos una comida.')),
      );
      return;
    }
    if (_step == 2 && _periodBudget <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Indicá un presupuesto para el período.')),
      );
      return;
    }
    if (_step < 3) {
      setState(() => _step++);
    } else {
      _createPlan();
    }
  }

  Future<void> _createPlan() async {
    if (_generating) return;
    setState(() => _generating = true);
    final preferences = await SharedPreferences.getInstance();
    final dates = _datesForPeriod();
    final orderedMoments = _moments.where(_selectedMoments.contains).toList();
    final slots = _readPlanMap(preferences.getString('meal_plan_slots_v1'));
    final meals = _readPlanMap(preferences.getString('meal_plan_v1'));
    for (final date in dates) {
      slots[_planDateKey(date)] = List<String>.from(orderedMoments);
    }

    final usedRecipes = <Recipe>[];
    var catalogWarning = false;
    if (_automatic) {
      try {
        final pools = await _recipePools(orderedMoments);
        for (final dateEntry in dates.indexed) {
          final dateKey = _planDateKey(dateEntry.$2);
          final existing = (meals[dateKey] as List<dynamic>? ?? const [])
              .whereType<Map<String, dynamic>>()
              .where(
                (meal) => !orderedMoments.contains(meal['type'] as String?),
              )
              .toList();
          final generated = <Map<String, String>>[];
          for (final momentEntry in orderedMoments.indexed) {
            final pool = pools[momentEntry.$2] ?? const <Recipe>[];
            if (pool.isEmpty) continue;
            final recipe = pool[(dateEntry.$1 + momentEntry.$1) % pool.length];
            generated.add({'type': momentEntry.$2, 'title': recipe.title});
            usedRecipes.add(recipe);
          }
          meals[dateKey] = [...existing, ...generated];
        }
      } on Object {
        catalogWarning = true;
      }
    }

    final missing = _findMissingIngredients(usedRecipes);
    await preferences.setString('meal_plan_slots_v1', jsonEncode(slots));
    await preferences.setString('meal_plan_v1', jsonEncode(meals));
    await preferences.setString(
      'meal_plan_setup_v1',
      jsonEncode({
        'period': _period.name,
        'moments': orderedMoments,
        'automatic': _automatic,
        'period_budget_ars': _periodBudget,
        'pantry_items_checked': _pantry.length,
        'updated_at': DateTime.now().toIso8601String(),
      }),
    );
    if (!mounted) return;
    setState(() {
      _missingIngredients = missing;
      _generatedMeals = usedRecipes.length;
      _catalogWarning = catalogWarning;
      _generating = false;
      _finished = true;
    });
  }

  Future<Map<String, List<Recipe>>> _recipePools(List<String> moments) async {
    final categories = moments
        .map((moment) => _categoryByMoment[moment]!)
        .toSet()
        .toList();
    final categoryPages = await Future.wait(
      categories.map(
        (category) => RecipeApi.catalogPage(
          category: category,
          perPage: 8,
        ).then((page) => MapEntry(category, page.recipes)),
      ),
    );
    final previewsByCategory = Map.fromEntries(categoryPages);
    final previewIds = <int>{};
    for (final previews in previewsByCategory.values) {
      previewIds.addAll(
        previews.take(3).map((recipe) => recipe.id).whereType<int>(),
      );
    }
    final details = await Future.wait(previewIds.map(RecipeApi.recipe));
    final detailsById = {for (final recipe in details) recipe.id!: recipe};
    return {
      for (final moment in moments)
        moment: (previewsByCategory[_categoryByMoment[moment]] ?? const [])
            .take(3)
            .map((preview) => detailsById[preview.id])
            .whereType<Recipe>()
            .toList(),
    };
  }

  List<String> _findMissingIngredients(List<Recipe> recipes) {
    final pantry = _pantry.map(_normalizeFoodName).toList();
    final missing = <String, String>{};
    for (final recipe in recipes) {
      for (final ingredient in recipe.ingredients) {
        final name = ingredient.name.trim();
        if (name.isEmpty || name.length > 70) continue;
        final normalized = _normalizeFoodName(name);
        final available = pantry.any(
          (item) => item.contains(normalized) || normalized.contains(item),
        );
        if (!available) missing.putIfAbsent(normalized, () => name);
      }
    }
    final values = missing.values.toList()..sort();
    return values.take(30).toList();
  }

  String _normalizeFoodName(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[áàä]'), 'a')
      .replaceAll(RegExp(r'[éèë]'), 'e')
      .replaceAll(RegExp(r'[íìï]'), 'i')
      .replaceAll(RegExp(r'[óòö]'), 'o')
      .replaceAll(RegExp(r'[úùü]'), 'u')
      .replaceAll(RegExp(r'[^a-z0-9ñ ]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  Map<String, dynamic> _readPlanMap(String? encoded) {
    if (encoded == null) return {};
    try {
      return Map<String, dynamic>.from(jsonDecode(encoded) as Map);
    } on Object {
      return {};
    }
  }

  List<DateTime> _datesForPeriod() {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    return List.generate(
      _periodDays,
      (index) => start.add(Duration(days: index)),
    );
  }

  Future<void> _addMissingAndOpenShopping() async {
    final data = AppDataService();
    for (final ingredient in _missingIngredients) {
      await data.addShoppingItem(ingredient);
    }
    if (mounted) {
      Navigator.of(context).pop(_PlanWizardDestination.shopping);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_finished) return _buildResult();
    return Scaffold(
      backgroundColor: const Color(0xFFF7F5EF),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF7F5EF),
        title: Text(widget.modifying ? 'Modificar plan' : 'Crear plan'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 8, 22, 4),
            child: LinearProgressIndicator(
              value: (_step + 1) / 4,
              minHeight: 7,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          Expanded(child: _buildStep()),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(18, 8, 18, 14),
            child: Row(
              children: [
                if (_step > 0) ...[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => setState(() => _step--),
                      child: const Text('Atrás'),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: _generating ? null : _next,
                    icon: _generating
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            _step == 3
                                ? Icons.auto_fix_high_rounded
                                : Icons.arrow_forward_rounded,
                          ),
                    label: Text(
                      _generating
                          ? 'Armando el plan…'
                          : _step == 3
                          ? 'Crear plan y revisar faltantes'
                          : 'Continuar',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 24),
      children: switch (_step) {
        0 => _periodStep(),
        1 => _mealStep(),
        2 => _budgetStep(),
        _ => _pantryStep(),
      },
    );
  }

  List<Widget> _periodStep() => [
    const _WizardTitle(
      eyebrow: 'PASO 1 DE 4',
      title: '¿Cuánto querés planificar?',
      subtitle: 'Podés organizar un día, los próximos 7 días o todo el mes.',
    ),
    const SizedBox(height: 24),
    SegmentedButton<_PlanPeriod>(
      segments: const [
        ButtonSegment(value: _PlanPeriod.day, label: Text('Día')),
        ButtonSegment(value: _PlanPeriod.week, label: Text('Semana')),
        ButtonSegment(value: _PlanPeriod.month, label: Text('Mes')),
      ],
      selected: {_period},
      showSelectedIcon: false,
      onSelectionChanged: (value) => _setPeriod(value.first),
    ),
    const SizedBox(height: 22),
    _WizardInfoCard(
      icon: Icons.calendar_month_rounded,
      title: 'Plan para $_periodDays ${_periodDays == 1 ? 'día' : 'días'}',
      subtitle:
          'Empezando hoy. Después vas a poder reorganizar cualquier comida.',
    ),
  ];

  List<Widget> _mealStep() => [
    const _WizardTitle(
      eyebrow: 'PASO 2 DE 4',
      title: '¿Qué momentos incluimos?',
      subtitle:
          'Elegí comidas y colaciones. Podés dejar solamente las que necesites.',
    ),
    const SizedBox(height: 20),
    SwitchListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      value: _automatic,
      onChanged: (value) => setState(() => _automatic = value),
      title: const Text(
        'Armar las recetas automáticamente',
        style: TextStyle(fontWeight: FontWeight.w900),
      ),
      subtitle: const Text(
        'Si lo desactivás, dejamos los espacios para que elijas vos.',
      ),
    ),
    const SizedBox(height: 14),
    ..._moments.map(
      (moment) => CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        value: _selectedMoments.contains(moment),
        controlAffinity: ListTileControlAffinity.leading,
        title: Text(
          moment,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        onChanged: (selected) => setState(() {
          if (selected ?? false) {
            _selectedMoments.add(moment);
          } else {
            _selectedMoments.remove(moment);
          }
        }),
      ),
    ),
  ];

  List<Widget> _budgetStep() => [
    const _WizardTitle(
      eyebrow: 'PASO 3 DE 4',
      title: '¿Qué presupuesto usamos?',
      subtitle:
          'Este monto corresponde solamente al período que estás armando.',
    ),
    const SizedBox(height: 24),
    TextField(
      controller: _budgetController,
      keyboardType: TextInputType.number,
      inputFormatters: const [_PlanThousandsFormatter()],
      decoration: InputDecoration(
        labelText: 'Presupuesto para la $_periodLabel',
        prefixText: r'$ ',
        suffixText: 'ARS',
        border: const OutlineInputBorder(),
      ),
    ),
    const SizedBox(height: 16),
    _WizardInfoCard(
      icon: Icons.account_balance_wallet_outlined,
      title: _monthlyBudget > 0
          ? 'Presupuesto mensual: ${_formatPlanMoney(_monthlyBudget)}'
          : 'Sin presupuesto mensual configurado',
      subtitle: _monthlyBudget > 0
          ? 'Sugerimos una parte proporcional, pero podés cambiarla.'
          : 'El monto del período quedará guardado para controlar las compras.',
    ),
  ];

  List<Widget> _pantryStep() => [
    const _WizardTitle(
      eyebrow: 'PASO 4 DE 4',
      title: 'Revisemos tu despensa.',
      subtitle:
          'Usaremos lo que ya tenés y separaremos únicamente los faltantes.',
    ),
    const SizedBox(height: 22),
    _WizardInfoCard(
      icon: Icons.kitchen_outlined,
      title: '${_pantry.length} productos encontrados',
      subtitle: _pantry.isEmpty
          ? 'Tu despensa está vacía. Podremos armar el plan, pero habrá más productos para comprar.'
          : _pantry.take(5).join(' · '),
    ),
    const SizedBox(height: 14),
    _WizardInfoCard(
      icon: Icons.shopping_cart_checkout_rounded,
      title: 'Presupuesto: ${_formatPlanMoney(_periodBudget)}',
      subtitle:
          'Si falta algo, te propondremos agregarlo a Compras y comparar supermercados.',
    ),
  ];

  Widget _buildResult() {
    final hasMissing = _missingIngredients.isNotEmpty;
    return Scaffold(
      backgroundColor: const Color(0xFFF7F5EF),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: const Color(0xFFF7F5EF),
        title: const Text('Plan listo'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 30),
        children: [
          const CircleAvatar(
            radius: 34,
            backgroundColor: Color(0xFFDFFF64),
            foregroundColor: Color(0xFF171713),
            child: Icon(Icons.check_rounded, size: 38),
          ),
          const SizedBox(height: 18),
          Text(
            _automatic && !_catalogWarning
                ? 'Armamos $_generatedMeals comidas para tu $_periodLabel.'
                : 'Preparamos la estructura de tu $_periodLabel.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 10),
          Text(
            _catalogWarning
                ? 'El catálogo no respondió a tiempo. Los espacios quedaron listos para completarlos manualmente.'
                : 'Revisamos ${_pantry.length} productos de tu despensa con un presupuesto de ${_formatPlanMoney(_periodBudget)}.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF68675F), height: 1.4),
          ),
          if (hasMissing) ...[
            const SizedBox(height: 24),
            Text(
              '${_missingIngredients.length} faltantes detectados',
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: _missingIngredients
                  .take(12)
                  .map((ingredient) => Chip(label: Text(ingredient)))
                  .toList(),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _addMissingAndOpenShopping,
              icon: const Icon(Icons.shopping_cart_checkout_rounded),
              label: const Text('Agregar faltantes y comparar supermercados'),
            ),
          ],
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () =>
                Navigator.of(context).pop(_PlanWizardDestination.calendar),
            icon: const Icon(Icons.calendar_month_rounded),
            label: const Text('Ver calendario'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Volver a Inicio'),
          ),
        ],
      ),
    );
  }
}

class _WizardTitle extends StatelessWidget {
  const _WizardTitle({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
  });

  final String eyebrow;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          eyebrow,
          style: const TextStyle(
            fontSize: 11,
            letterSpacing: 1.2,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 9),
        Text(
          title,
          style: const TextStyle(
            fontSize: 34,
            height: 1.05,
            fontWeight: FontWeight.w900,
            letterSpacing: -1,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          subtitle,
          style: const TextStyle(color: Color(0xFF68675F), height: 1.4),
        ),
      ],
    );
  }
}

class _WizardInfoCard extends StatelessWidget {
  const _WizardInfoCard({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: const Color(0xFFE4E0D6)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            backgroundColor: const Color(0xFFF0F4DF),
            foregroundColor: const Color(0xFF171713),
            child: Icon(icon),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Color(0xFF68675F),
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanThousandsFormatter extends TextInputFormatter {
  const _PlanThousandsFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final formatted = digits.isEmpty
        ? ''
        : _formatPlanDigits(int.parse(digits));
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

String _formatPlanDigits(int value) {
  final digits = value.toString();
  final buffer = StringBuffer();
  for (var index = 0; index < digits.length; index++) {
    if (index > 0 && (digits.length - index) % 3 == 0) buffer.write('.');
    buffer.write(digits[index]);
  }
  return buffer.toString();
}

String _formatPlanMoney(double value) =>
    r'$ ' + _formatPlanDigits(value.round());

String _planDateKey(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

class _AskCard extends StatelessWidget {
  const _AskCard();

  static void openAssistant(BuildContext context) {
    final parentContext = context;
    final selectedIngredients = <String>{};
    var customIngredients = '';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setModalState) {
          const options = ['Pollo', 'Carne', 'Pasta', 'Verduras', 'Arroz'];
          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: Container(
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 26),
              decoration: const BoxDecoration(
                color: Color(0xFFF7F5EF),
                borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
              ),
              child: SafeArea(
                top: false,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 42,
                          height: 5,
                          decoration: BoxDecoration(
                            color: const Color(0xFFD0CDC3),
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                      const SizedBox(height: 26),
                      const Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: Color(0xFFDFFF64),
                            child: Icon(
                              Icons.auto_awesome_rounded,
                              color: Color(0xFF171713),
                            ),
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              '¿Con qué cocinamos?',
                              style: TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.7,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Elegí algo rápido o contame qué tenés en casa.',
                        style: TextStyle(
                          color: Color(0xFF5E5D55),
                          fontSize: 15,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 22),
                      Wrap(
                        spacing: 9,
                        runSpacing: 9,
                        children: options.map((ingredient) {
                          final selected = selectedIngredients.contains(
                            ingredient,
                          );
                          return FilterChip(
                            label: Text(ingredient),
                            selected: selected,
                            onSelected: (value) => setModalState(() {
                              if (value) {
                                selectedIngredients.add(ingredient);
                              } else {
                                selectedIngredients.remove(ingredient);
                              }
                            }),
                            selectedColor: const Color(0xFFDFFF64),
                            checkmarkColor: const Color(0xFF171713),
                            side: const BorderSide(color: Color(0xFFD9D6CC)),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 20),
                      TextField(
                        onChanged: (value) => customIngredients = value,
                        minLines: 2,
                        maxLines: 4,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          hintText: 'Ej: tengo huevos, queso y medio tomate...',
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: const BorderSide(
                              color: Color(0xFFD9D6CC),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: const BorderSide(
                              color: Color(0xFFD9D6CC),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      FilledButton.icon(
                        onPressed: () {
                          final typedIngredients = customIngredients.trim();
                          final ingredients = [
                            ...selectedIngredients,
                            if (typedIngredients.isNotEmpty) typedIngredients,
                          ];
                          if (ingredients.isEmpty) {
                            ScaffoldMessenger.of(sheetContext).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Elegí o escribí al menos un ingrediente.',
                                ),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                            return;
                          }
                          Navigator.of(sheetContext).pop();
                          Navigator.of(parentContext).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  _SuggestionsScreen(ingredients: ingredients),
                            ),
                          );
                        },
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(56),
                          backgroundColor: const Color(0xFF171713),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        icon: const Icon(Icons.arrow_forward_rounded),
                        label: const Text(
                          'Buscar ideas',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF171713),
        borderRadius: BorderRadius.circular(26),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1F171713),
            blurRadius: 24,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.auto_awesome_rounded,
                color: Color(0xFFDFFF64),
                size: 19,
              ),
              SizedBox(width: 8),
              Text(
                'ASISTENTE',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 11,
                  letterSpacing: 1.4,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Text(
            'Tenés pollo.\nHagamos algo bueno.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 25,
              height: 1.12,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: () => openAssistant(context),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDFFF64),
              foregroundColor: const Color(0xFF171713),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            ),
            icon: const Icon(Icons.arrow_forward_rounded, size: 19),
            label: const Text(
              'Decime qué cocinar',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
      ],
    );
  }
}

class _QuickIdeas extends StatelessWidget {
  const _QuickIdeas();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _QuickCard(
            icon: Icons.bolt_rounded,
            label: 'En 20\nminutos',
            onTap: () => _AskCard.openAssistant(context),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _QuickCard(
            icon: Icons.inventory_2_outlined,
            label: 'Con lo\nque tenés',
            onTap: () => _AskCard.openAssistant(context),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _QuickCard(
            icon: Icons.eco_outlined,
            label: 'Algo\nliviano',
            onTap: () => _AskCard.openAssistant(context),
          ),
        ),
      ],
    );
  }
}

class _QuickCard extends StatelessWidget {
  const _QuickCard({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFE8E5DC)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 23),
              const SizedBox(height: 16),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SuggestionsScreen extends StatefulWidget {
  const _SuggestionsScreen({required this.ingredients});

  final List<String> ingredients;

  @override
  State<_SuggestionsScreen> createState() => _SuggestionsScreenState();
}

class _SuggestionsScreenState extends State<_SuggestionsScreen> {
  late final Future<List<Recipe>> _apiRecipes;

  @override
  void initState() {
    super.initState();
    _apiRecipes = RecipeApi.publishedRecipes();
  }

  @override
  Widget build(BuildContext context) {
    final fallbackRecipes = const [
      Recipe(
        title: 'Pollo dorado con arroz cremoso',
        description: 'Reconfortante, simple y listo en una sola sartén.',
        time: '30 min',
        difficulty: 'Fácil',
        match: 'Tenés 7 de 9',
        icon: Icons.rice_bowl_rounded,
        colors: [Color(0xFFE4A34D), Color(0xFF94512E)],
        ingredients: [
          RecipeIngredient(
            name: 'Pechuga de pollo',
            quantity: 350,
            unit: 'g',
            available: true,
          ),
          RecipeIngredient(
            name: 'Arroz',
            quantity: 160,
            unit: 'g',
            available: true,
          ),
          RecipeIngredient(
            name: 'Cebolla',
            quantity: 1,
            unit: 'u',
            available: true,
          ),
          RecipeIngredient(
            name: 'Ajo',
            quantity: 1,
            unit: 'diente',
            available: true,
          ),
          RecipeIngredient(
            name: 'Caldo',
            quantity: 450,
            unit: 'ml',
            available: true,
          ),
          RecipeIngredient(
            name: 'Crema',
            quantity: 100,
            unit: 'ml',
            available: false,
          ),
          RecipeIngredient(
            name: 'Queso rallado',
            quantity: 40,
            unit: 'g',
            available: true,
          ),
          RecipeIngredient(
            name: 'Aceite de oliva',
            quantity: 1,
            unit: 'cda',
            available: true,
          ),
          RecipeIngredient(
            name: 'Perejil',
            quantity: 1,
            unit: 'puñado',
            available: false,
          ),
        ],
        steps: [
          'Cortá el pollo en cubos parejos y condimentalo con sal y pimienta.',
          'Doralo en una sartén amplia con aceite. Retiralo y reservá.',
          'Rehogá la cebolla y el ajo; agregá el arroz y mezclá durante un minuto.',
          'Sumá el caldo de a poco y cociná hasta que el arroz esté cremoso.',
          'Volvé a incorporar el pollo, agregá crema y queso, y terminá con perejil.',
        ],
      ),
      Recipe(
        title: 'Pasta rápida de la despensa',
        description: 'Cremosa, intensa y con muy pocas cosas.',
        time: '20 min',
        difficulty: 'Muy fácil',
        match: 'Tenés 5 de 6',
        icon: Icons.ramen_dining_rounded,
        colors: [Color(0xFFE57752), Color(0xFF8B2F31)],
        ingredients: [
          RecipeIngredient(
            name: 'Pasta seca',
            quantity: 200,
            unit: 'g',
            available: true,
          ),
          RecipeIngredient(
            name: 'Tomates',
            quantity: 2,
            unit: 'u',
            available: true,
          ),
          RecipeIngredient(
            name: 'Ajo',
            quantity: 2,
            unit: 'dientes',
            available: true,
          ),
          RecipeIngredient(
            name: 'Queso crema',
            quantity: 100,
            unit: 'g',
            available: false,
          ),
          RecipeIngredient(
            name: 'Aceite de oliva',
            quantity: 2,
            unit: 'cdas',
            available: true,
          ),
          RecipeIngredient(
            name: 'Albahaca',
            quantity: 1,
            unit: 'puñado',
            available: true,
          ),
        ],
        steps: [
          'Herví la pasta en abundante agua con sal hasta que quede al dente.',
          'Dorá el ajo en aceite y agregá los tomates cortados.',
          'Sumá el queso crema y un poco del agua de cocción.',
          'Incorporá la pasta, mezclá bien y terminá con albahaca.',
        ],
      ),
      Recipe(
        title: 'Salteado fresco de verduras',
        description: 'Liviano, crocante y adaptable a lo que haya.',
        time: '25 min',
        difficulty: 'Fácil',
        match: 'Tenés 6 de 8',
        icon: Icons.eco_rounded,
        colors: [Color(0xFF7EA66A), Color(0xFF315E49)],
        ingredients: [
          RecipeIngredient(
            name: 'Brócoli',
            quantity: 1,
            unit: 'u',
            available: true,
          ),
          RecipeIngredient(
            name: 'Zanahoria',
            quantity: 1,
            unit: 'u',
            available: true,
          ),
          RecipeIngredient(
            name: 'Morrón',
            quantity: 1,
            unit: 'u',
            available: true,
          ),
          RecipeIngredient(
            name: 'Cebolla morada',
            quantity: 1,
            unit: 'u',
            available: true,
          ),
          RecipeIngredient(
            name: 'Salsa de soja',
            quantity: 2,
            unit: 'cdas',
            available: true,
          ),
          RecipeIngredient(
            name: 'Jengibre',
            quantity: 1,
            unit: 'cdita',
            available: false,
          ),
          RecipeIngredient(
            name: 'Semillas de sésamo',
            quantity: 1,
            unit: 'cda',
            available: false,
          ),
          RecipeIngredient(
            name: 'Arroz cocido',
            quantity: 250,
            unit: 'g',
            available: true,
          ),
        ],
        steps: [
          'Cortá todas las verduras en piezas de tamaño similar.',
          'Calentá muy bien una sartén amplia o wok.',
          'Salteá las verduras por tandas para que queden crocantes.',
          'Agregá soja y jengibre, mezclá y serví sobre el arroz.',
        ],
      ),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF7F5EF),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        leading: IconButton.filledTonal(
          tooltip: 'Volver',
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(22, 8, 22, 36),
        children: [
          const Text(
            'ENCONTRAMOS ESTO',
            style: TextStyle(
              fontSize: 11,
              letterSpacing: 1.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Tres ideas con\nlo que tenés.',
            style: Theme.of(context).textTheme.displaySmall,
          ),
          const SizedBox(height: 14),
          Text(
            'Buscamos a partir de: ${widget.ingredients.join(', ')}.',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: 24),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: widget.ingredients
                .map(
                  (ingredient) => Chip(
                    avatar: const Icon(Icons.check_rounded, size: 16),
                    label: Text(ingredient),
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: Color(0xFFE1DED4)),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 28),
          FutureBuilder<List<Recipe>>(
            future: _apiRecipes,
            builder: (context, snapshot) {
              final recipes = snapshot.data ?? fallbackRecipes;
              return Column(
                children: [
                  if (snapshot.connectionState == ConnectionState.waiting)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 16),
                      child: LinearProgressIndicator(
                        color: Color(0xFFDFFF64),
                        backgroundColor: Colors.white,
                      ),
                    ),
                  ...recipes.map(
                    (recipe) => Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: _SuggestionCard(recipe: recipe),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).pop(),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              foregroundColor: const Color(0xFF171713),
              side: const BorderSide(color: Color(0xFFD6D3C9)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
            icon: const Icon(Icons.tune_rounded),
            label: const Text(
              'Cambiar ingredientes',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _SuggestionCard extends StatelessWidget {
  const _SuggestionCard({required this.recipe});

  final Recipe recipe;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => RecipeDetailScreen(recipe: recipe),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 150,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: recipe.colors,
                ),
              ),
              child: Stack(
                children: [
                  Center(
                    child: Container(
                      width: 108,
                      height: 108,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white38, width: 5),
                      ),
                      child: Icon(recipe.icon, color: Colors.white, size: 58),
                    ),
                  ),
                  Positioned(
                    top: 14,
                    right: 14,
                    child: IconButton.filled(
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF171713),
                      ),
                      onPressed: () {},
                      icon: const Icon(Icons.favorite_border_rounded),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _RecipeMeta(
                        icon: Icons.schedule_rounded,
                        label: recipe.time,
                      ),
                      const SizedBox(width: 14),
                      _RecipeMeta(
                        icon: Icons.signal_cellular_alt_rounded,
                        label: recipe.difficulty,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    recipe.title,
                    style: const TextStyle(
                      fontSize: 21,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    recipe.description,
                    style: const TextStyle(
                      color: Color(0xFF67665E),
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDFFF64),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      recipe.match,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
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
}

class _RecipeMeta extends StatelessWidget {
  const _RecipeMeta({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: const Color(0xFF67665E)),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF67665E),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
