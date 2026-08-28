import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/app_data_service.dart';
import '../../services/assistant_api.dart';
import '../../services/food_profile_service.dart';
import '../../services/grocery_budget_service.dart';
import '../../services/supermarket_api.dart';
import '../onboarding/food_profile_screen.dart';
import '../recipes/my_recipes_screen.dart';

const _ink = Color(0xFF171713);
const _cream = Color(0xFFF7F5EF);
const _accent = Color(0xFFDFFF64);

class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  final _data = AppDataService();
  int _householdSize = 2;
  int _shoppingItems = 0;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final values = await Future.wait([
      _data.householdSize(),
      _data.shoppingList().then((items) => items.length),
    ]);
    if (!mounted) return;
    setState(() {
      _householdSize = values[0];
      _shoppingItems = values[1];
    });
  }

  Future<void> _open(Widget screen) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => screen));
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: _cream,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 110),
          children: [
            const Text(
              'MENÚ',
              style: TextStyle(
                fontSize: 12,
                letterSpacing: 1.4,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Todo lo tuyo,\nen un lugar.',
              style: TextStyle(
                fontSize: 42,
                height: 1.02,
                letterSpacing: -1.8,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 22),
            InkWell(
              onTap: () => _open(const AccountScreen()),
              borderRadius: BorderRadius.circular(24),
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: _ink,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: const Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: _accent,
                      foregroundColor: _ink,
                      child: Text(
                        'EZ',
                        style: TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                    SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Eze',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'Cuenta · Plan gratuito',
                            style: TextStyle(color: Colors.white60),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: Colors.white),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            _MenuTile(
              icon: Icons.shopping_cart_outlined,
              title: 'Lista del súper',
              subtitle: _shoppingItems == 0
                  ? 'Armá tu lista y compará precios'
                  : '$_shoppingItems productos · comparar en 3 supermercados',
              onTap: () => _open(const ShoppingListScreen()),
            ),
            _MenuTile(
              icon: Icons.groups_outlined,
              title: 'Integrantes del hogar',
              subtitle: '$_householdSize personas · recetas adaptadas',
              onTap: () => _open(const HouseholdScreen()),
            ),
            _MenuTile(
              icon: Icons.menu_book_outlined,
              title: 'Mis recetas',
              subtitle: 'Creá, guardá o compartí tus recetas',
              onTap: () => _open(const MyRecipesScreen()),
            ),
            _MenuTile(
              icon: Icons.account_balance_wallet_outlined,
              title: 'Pagos, suscripción y wallet',
              subtitle: 'Plan, medios de pago y movimientos',
              onTap: () =>
                  _open(const AccountScreen(initialSection: 'billing')),
            ),
            _MenuTile(
              icon: Icons.tune_rounded,
              title: 'Preferencias',
              subtitle: 'Objetivos, salud, presupuesto y personalización',
              onTap: () => _open(const FoodProfileScreen()),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 5),
      leading: CircleAvatar(
        backgroundColor: Colors.white,
        foregroundColor: _ink,
        child: Icon(icon),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
    );
  }
}

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key, this.initialSection});

  final String? initialSection;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cream,
      appBar: AppBar(
        backgroundColor: _cream,
        title: const Text('Cuenta y pagos'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
        children: [
          const _AccountHeader(),
          const SizedBox(height: 22),
          if (initialSection == 'billing')
            const Text(
              'PAGOS Y PLAN',
              style: TextStyle(
                fontSize: 12,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w900,
              ),
            ),
          const SizedBox(height: 8),
          const _InfoCard(
            icon: Icons.workspace_premium_outlined,
            title: 'Suscripción',
            value: 'Plan gratuito',
            detail: 'Administrá o mejorá tu plan',
          ),
          const _InfoCard(
            icon: Icons.credit_card_outlined,
            title: 'Medios de pago',
            value: 'Sin medios guardados',
            detail: 'Agregá una tarjeta o billetera',
          ),
          const _InfoCard(
            icon: Icons.account_balance_wallet_outlined,
            title: 'Wallet',
            value: r'$ 0',
            detail: 'Créditos, reintegros y movimientos',
          ),
          const SizedBox(height: 18),
          const Text(
            'DATOS DE LA CUENTA',
            style: TextStyle(
              fontSize: 12,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w900,
            ),
          ),
          const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.person_outline),
            title: Text('Nombre'),
            subtitle: Text('Eze'),
            trailing: Icon(Icons.edit_outlined),
          ),
          const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.email_outlined),
            title: Text('Correo'),
            subtitle: Text('Se completará al conectar el login'),
            trailing: Icon(Icons.chevron_right_rounded),
          ),
          const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.location_on_outlined),
            title: Text('Dirección y código postal'),
            subtitle: Text('Necesario para precios y disponibilidad'),
            trailing: Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }
}

class _AccountHeader extends StatelessWidget {
  const _AccountHeader();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _ink,
        borderRadius: BorderRadius.circular(24),
      ),
      child: const Row(
        children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: _accent,
            foregroundColor: _ink,
            child: Text('EZ', style: TextStyle(fontWeight: FontWeight.w900)),
          ),
          SizedBox(width: 15),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Eze',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 21,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text('Cuenta local', style: TextStyle(color: Colors.white60)),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.title,
    required this.value,
    required this.detail,
  });

  final IconData icon;
  final String title;
  final String value;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: Icon(icon),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text('$value · $detail'),
        trailing: const Icon(Icons.chevron_right_rounded),
      ),
    );
  }
}

class HouseholdScreen extends StatefulWidget {
  const HouseholdScreen({super.key});

  @override
  State<HouseholdScreen> createState() => _HouseholdScreenState();
}

class _HouseholdScreenState extends State<HouseholdScreen> {
  final _data = AppDataService();
  List<String> _members = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final members = await _data.householdMembers();
    if (mounted) setState(() => _members = members);
  }

  Future<void> _add() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Agregar integrante'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Nombre'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Agregar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty || _members.length >= 12) return;
    setState(() => _members.add(name));
    await _data.saveHouseholdMembers(_members);
  }

  Future<void> _remove(int index) async {
    if (_members.length == 1) return;
    setState(() => _members.removeAt(index));
    await _data.saveHouseholdMembers(_members);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cream,
      appBar: AppBar(
        backgroundColor: _cream,
        title: const Text('Integrantes del hogar'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _members.length >= 12 ? null : _add,
        backgroundColor: _accent,
        foregroundColor: _ink,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Agregar'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
        children: [
          Text(
            '${_members.length} ${_members.length == 1 ? 'persona' : 'personas'}',
            style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          const Text(
            'Todas las recetas se abrirán adaptadas automáticamente a esta cantidad.',
          ),
          const SizedBox(height: 22),
          ..._members.asMap().entries.map(
            (entry) => Card(
              elevation: 0,
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: entry.key == 0
                      ? _accent
                      : const Color(0xFFE8EED6),
                  child: Text(entry.value.characters.first.toUpperCase()),
                ),
                title: Text(
                  entry.value,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(
                  entry.key == 0 ? 'Administrador del hogar' : 'Integrante',
                ),
                trailing: entry.key == 0
                    ? null
                    : IconButton(
                        onPressed: () => _remove(entry.key),
                        icon: const Icon(Icons.delete_outline_rounded),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ShoppingListScreen extends StatefulWidget {
  const ShoppingListScreen({super.key});

  @override
  State<ShoppingListScreen> createState() => _ShoppingListScreenState();
}

class _ShoppingListScreenState extends State<ShoppingListScreen> {
  final _data = AppDataService();
  final _budgetService = GroceryBudgetService();
  final _controller = TextEditingController();
  List<String> _items = [];
  GroceryBudgetStatus? _budgetStatus;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final items = await _data.shoppingList();
    final profile = await FoodProfileService().load();
    final budgetStatus = await _budgetService.status(profile);
    if (mounted) {
      setState(() {
        _items = items;
        _budgetStatus = budgetStatus;
      });
    }
  }

  Future<void> _add() async {
    final item = _controller.text.trim();
    if (item.isEmpty) return;
    final clarified = await _clarifyProduct(item);
    if (clarified == null) return;
    await _data.addShoppingItem(clarified);
    _controller.clear();
    await _load();
  }

  Future<void> _remove(String item) async {
    await _data.removeShoppingItem(item);
    await _load();
  }

  Future<void> _refine(String item) async {
    final clarified = await _clarifyProduct(item);
    if (clarified == null || clarified == item) return;
    await _data.replaceShoppingItem(item, clarified);
    await _load();
  }

  Future<void> _search() async {
    for (final item in List<String>.from(_items)) {
      if (_productClarifications(item).isEmpty) continue;
      final clarified = await _clarifyProduct(item);
      if (clarified == null) return;
      if (clarified != item) {
        await _data.replaceShoppingItem(item, clarified);
      }
    }
    await _load();
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SupermarketComparisonScreen(products: _items),
      ),
    );
    await _load();
  }

  Future<String?> _clarifyProduct(String item) {
    final options = _productClarifications(item);
    if (options.isEmpty) return Future.value(item);
    return showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Precisemos el producto',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 6),
                Text(
                  '“$item” puede mostrar resultados muy distintos. ¿Cuál necesitás?',
                ),
                const SizedBox(height: 14),
                ...options.map(
                  (option) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(
                      backgroundColor: _accent,
                      foregroundColor: _ink,
                      child: Icon(Icons.check_rounded),
                    ),
                    title: Text(
                      option,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    onTap: () => Navigator.of(context).pop(option),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cream,
      appBar: AppBar(
        backgroundColor: _cream,
        title: const Text('Lista del súper'),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(18, 8, 18, 14),
        child: FilledButton.icon(
          onPressed: _items.isEmpty ? null : _search,
          icon: const Icon(Icons.price_check_rounded),
          label: Text(
            _items.any((item) => _productClarifications(item).isNotEmpty)
                ? 'Precisar y buscar en 3 supermercados'
                : 'Buscar en 3 supermercados',
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 30),
        children: [
          const Text(
            '¿Qué necesitás?',
            style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          const Text('Buscaremos opciones en ChangoMás, Carrefour y Jumbo.'),
          if (_budgetStatus != null) ...[
            const SizedBox(height: 16),
            _MonthlyBudgetCard(
              status: _budgetStatus!,
              onTap: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const FoodProfileScreen(),
                  ),
                );
                await _load();
              },
            ),
          ],
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _add(),
                  decoration: const InputDecoration(
                    labelText: 'Agregar producto',
                    hintText: 'Ej: leche descremada 1 L',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: _add,
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (_items.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 70),
              child: Column(
                children: [
                  Icon(Icons.shopping_basket_outlined, size: 54),
                  SizedBox(height: 12),
                  Text(
                    'Tu lista está vacía',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            )
          else
            ..._items.map(
              (item) => Dismissible(
                key: ValueKey(item),
                direction: DismissDirection.endToStart,
                onDismissed: (_) => _remove(item),
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 20),
                  color: Colors.red.shade100,
                  child: const Icon(Icons.delete_outline_rounded),
                ),
                child: CheckboxListTile(
                  value: false,
                  onChanged: (_) {},
                  title: Text(
                    item,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: _productClarifications(item).isEmpty
                      ? null
                      : Align(
                          alignment: Alignment.centerLeft,
                          child: ActionChip(
                            avatar: const Icon(Icons.tune_rounded, size: 17),
                            label: const Text('Precisar para buscar mejor'),
                            onPressed: () => _refine(item),
                          ),
                        ),
                  controlAffinity: ListTileControlAffinity.leading,
                  secondary: IconButton(
                    onPressed: () => _remove(item),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

List<String> _productClarifications(String value) {
  return switch (value.trim().toLowerCase()) {
    'leche' => const [
      'Leche entera líquida 1 L',
      'Leche descremada líquida 1 L',
      'Leche entera en polvo 800 g',
      'Bebida vegetal 1 L',
    ],
    'leche entera' => const [
      'Leche entera líquida 1 L',
      'Leche entera en polvo 800 g',
    ],
    'manteca' => const ['Manteca 200 g', 'Manteca 100 g'],
    'arroz' => const [
      'Arroz largo fino 1 kg',
      'Arroz integral 1 kg',
      'Arroz parboil 1 kg',
    ],
    'salsa' => const [
      'Salsa de tomate 340 g',
      'Salsa blanca',
      'Salsa de soja',
      'Salsa picante',
    ],
    'galletas oreo' || 'galletitas oreo' => const [
      'Galletitas Oreo original 118 g',
      'Galletitas Oreo sin gluten 95 g',
      'Galletitas Oreo Golden vainilla 118 g',
    ],
    'queso' => const [
      'Queso cremoso',
      'Queso rallado',
      'Queso untable',
      'Queso en fetas',
    ],
    'carne' => const [
      'Carne picada',
      'Bifes de carne vacuna',
      'Milanesas de carne',
      'Carne para guiso',
    ],
    _ => const [],
  };
}

class SupermarketComparisonScreen extends StatefulWidget {
  const SupermarketComparisonScreen({super.key, required this.products});

  final List<String> products;

  @override
  State<SupermarketComparisonScreen> createState() =>
      _SupermarketComparisonScreenState();
}

class _SupermarketComparisonScreenState
    extends State<SupermarketComparisonScreen> {
  late Future<List<StoreComparison>> _comparison;
  GroceryBudgetStatus? _budgetStatus;

  @override
  void initState() {
    super.initState();
    _comparison = SupermarketApi().compare(widget.products);
    _loadBudget();
  }

  Future<void> _loadBudget() async {
    final profile = await FoodProfileService().load();
    final status = await GroceryBudgetService().status(profile);
    if (mounted) setState(() => _budgetStatus = status);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cream,
      appBar: AppBar(
        backgroundColor: _cream,
        title: const Text('Comparar precios'),
      ),
      body: FutureBuilder<List<StoreComparison>>(
        future: _comparison,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 14),
                  Text('Consultando las tres tiendas…'),
                ],
              ),
            );
          }
          if (snapshot.hasError) {
            return _ComparisonError(
              onRetry: () => setState(
                () => _comparison = SupermarketApi().compare(widget.products),
              ),
            );
          }
          final stores = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
            children: [
              const Text(
                'Elegí un supermercado',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 8),
              const Text(
                'Tocá uno para ver sus canastas económica, moderada y premium.',
              ),
              if (_budgetStatus != null) ...[
                const SizedBox(height: 16),
                _MonthlyBudgetCard(
                  status: _budgetStatus!,
                  onTap: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const FoodProfileScreen(),
                      ),
                    );
                    await _loadBudget();
                  },
                ),
              ],
              const SizedBox(height: 20),
              ...stores.map((store) {
                final lowest = store.tiers['economy']?.total ?? 0;
                return Card(
                  elevation: 0,
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(18),
                    leading: CircleAvatar(
                      backgroundColor: _ink,
                      foregroundColor: Colors.white,
                      child: Text(store.name.characters.first),
                    ),
                    title: Text(
                      store.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    subtitle: Text('Desde ${_money(lowest)} · 3 alternativas'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () async {
                      final recorded = await _showStore(context, store);
                      if (recorded) await _loadBudget();
                    },
                  ),
                );
              }),
              const SizedBox(height: 8),
              const Text(
                'Los precios y la disponibilidad son informativos y pueden cambiar según sucursal, ubicación y momento de compra.',
                style: TextStyle(fontSize: 12, color: Color(0xFF77756D)),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ComparisonError extends StatelessWidget {
  const _ComparisonError({required this.onRetry});
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(30),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_rounded, size: 50),
          const SizedBox(height: 14),
          const Text(
            'No pudimos consultar las tiendas',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          const Text('Revisá que la API local esté encendida.'),
          const SizedBox(height: 18),
          FilledButton(onPressed: onRetry, child: const Text('Reintentar')),
        ],
      ),
    ),
  );
}

Future<bool> _showStore(BuildContext context, StoreComparison store) async {
  const labels = {
    'economy': 'Económica',
    'moderate': 'Moderada',
    'premium': 'Premium',
  };
  return await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        builder: (context) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.84,
          maxChildSize: 0.94,
          builder: (context, controller) => ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.black26,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                store.name,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const Text('Tres formas de resolver tu lista'),
              const SizedBox(height: 18),
              ...labels.entries.map((entry) {
                final tier = store.tiers[entry.key]!;
                return Card(
                  elevation: 0,
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ExpansionTile(
                    initiallyExpanded: entry.key == 'economy',
                    title: Text(
                      entry.value,
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                    subtitle: Text(
                      '${_money(tier.total)}${tier.complete ? '' : ' · incompleta'}',
                    ),
                    children: [
                      ...tier.items.map(
                        (item) => ListTile(
                          leading: item.imageUrl == null
                              ? const Icon(Icons.shopping_bag_outlined)
                              : ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.network(
                                    item.imageUrl!,
                                    width: 44,
                                    height: 44,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) =>
                                        const Icon(Icons.shopping_bag_outlined),
                                  ),
                                ),
                          title: Text(
                            item.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            item.available ? item.brand : item.query,
                          ),
                          trailing: Text(
                            item.available ? _money(item.price) : 'Sin stock',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                        child: FilledButton.icon(
                          onPressed: tier.total <= 0
                              ? null
                              : () async {
                                  final recorded = await _registerPurchase(
                                    context,
                                    store: store.name,
                                    tierName: entry.value,
                                    tier: tier,
                                  );
                                  if (recorded && context.mounted) {
                                    Navigator.of(context).pop(true);
                                  }
                                },
                          icon: const Icon(Icons.receipt_long_outlined),
                          label: Text(
                            tier.complete
                                ? 'Registrar esta compra'
                                : 'Registrar compra disponible',
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ) ??
      false;
}

Future<bool> _registerPurchase(
  BuildContext context, {
  required String store,
  required String tierName,
  required BasketTier tier,
}) async {
  final profile = await FoodProfileService().load();
  final status = await GroceryBudgetService().status(profile);
  if (!context.mounted) return false;
  final amountController = TextEditingController(
    text: tier.total.round().toString(),
  );
  var clearList = tier.complete;
  final decision = await showDialog<String>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setDialogState) {
        final amount =
            double.tryParse(amountController.text.replaceAll('.', '')) ?? 0;
        final projected = status.spent + amount;
        final overBy = status.isUnlimited || status.limit <= 0
            ? 0.0
            : projected - status.limit;
        final overBudget = overBy > 0;
        return AlertDialog(
          title: const Text('Registrar compra'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$store · Canasta $tierName'),
                const SizedBox(height: 16),
                TextField(
                  controller: amountController,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) => setDialogState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Total real de la compra',
                    prefixText: r'$ ',
                    suffixText: 'ARS',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                if (status.isUnlimited)
                  Text(
                    'Llevás ${_money(status.spent)} gastados este mes. El modo Libre no aplica un límite.',
                  )
                else if (!status.isConfigured)
                  const Text(
                    'Todavía no configuraste el monto mensual. La compra quedará registrada igualmente.',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  )
                else ...[
                  Text(
                    'Gastado: ${_money(status.spent)} de ${_money(status.limit)}',
                  ),
                  const SizedBox(height: 5),
                  Text(
                    overBudget
                        ? 'Esta compra supera el presupuesto por ${_money(overBy)}.'
                        : 'Después de comprar quedarán ${_money(status.limit - projected)}.',
                    style: TextStyle(
                      color: overBudget ? const Color(0xFFB64C2A) : null,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: clearList,
                  onChanged: (value) =>
                      setDialogState(() => clearList = value ?? false),
                  title: const Text('Quitar estos productos de la lista'),
                  controlAffinity: ListTileControlAffinity.leading,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(overBudget ? 'Ajustar canasta' : 'Cancelar'),
            ),
            if (!status.isUnlimited && (!status.isConfigured || overBudget))
              TextButton(
                onPressed: () =>
                    Navigator.of(dialogContext).pop('increase_budget'),
                child: Text(
                  status.isConfigured
                      ? 'Aumentar presupuesto'
                      : 'Configurar presupuesto',
                ),
              ),
            FilledButton(
              onPressed: amount <= 0
                  ? null
                  : () => Navigator.of(dialogContext).pop('record'),
              child: Text(overBudget ? 'Registrar igualmente' : 'Confirmar'),
            ),
          ],
        );
      },
    ),
  );
  final amount =
      double.tryParse(amountController.text.replaceAll('.', '')) ?? 0;
  amountController.dispose();
  if (!context.mounted) return false;
  if (decision == 'increase_budget') {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const FoodProfileScreen()));
    return false;
  }
  if (decision != 'record' || amount <= 0) return false;
  await GroceryBudgetService().recordPurchase(
    store: store,
    tier: tierName,
    amount: amount,
  );
  if (clearList) await AppDataService().saveShoppingList([]);
  final updated = await GroceryBudgetService().status(profile);
  if (!context.mounted) return true;
  final message = updated.isUnlimited
      ? 'Compra registrada por ${_money(amount)}.'
      : updated.remaining >= 0
      ? 'Compra registrada. Quedan ${_money(updated.remaining)} este mes.'
      : 'Compra registrada. Presupuesto excedido por ${_money(-updated.remaining)}.';
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  return true;
}

class _MonthlyBudgetCard extends StatelessWidget {
  const _MonthlyBudgetCard({required this.status, required this.onTap});

  final GroceryBudgetStatus status;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final remaining = status.remaining;
    final color = status.isExceeded
        ? const Color(0xFFFFE0D2)
        : const Color(0xFFEAF4DF);
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.account_balance_wallet_outlined),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      status.isUnlimited
                          ? 'Presupuesto libre'
                          : status.isConfigured
                          ? 'Presupuesto mensual'
                          : 'Falta configurar el monto mensual',
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
              const SizedBox(height: 8),
              if (status.isUnlimited)
                Text('${_money(status.spent)} gastados este mes')
              else if (!status.isConfigured)
                const Text(
                  'Indicá cuánto podés gastar para controlar cada compra.',
                )
              else ...[
                Text(
                  '${_money(status.spent)} gastados de ${_money(status.limit)}',
                ),
                const SizedBox(height: 9),
                LinearProgressIndicator(
                  value: status.progress,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(8),
                  color: status.isExceeded ? const Color(0xFFB64C2A) : _ink,
                  backgroundColor: Colors.white70,
                ),
                const SizedBox(height: 7),
                Text(
                  remaining >= 0
                      ? 'Disponible: ${_money(remaining)}'
                      : 'Excedido: ${_money(-remaining)}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

String _money(double value) {
  final digits = value.round().toString();
  final buffer = StringBuffer();
  for (var index = 0; index < digits.length; index++) {
    if (index > 0 && (digits.length - index) % 3 == 0) buffer.write('.');
    buffer.write(digits[index]);
  }
  return r'$ ' + buffer.toString();
}

class AssistantChatScreen extends StatefulWidget {
  const AssistantChatScreen({super.key});

  @override
  State<AssistantChatScreen> createState() => _AssistantChatScreenState();
}

class _AssistantChatScreenState extends State<AssistantChatScreen> {
  final _api = AssistantApi();
  final _data = AppDataService();
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final List<AssistantMessage> _messages = [
    const AssistantMessage(
      role: 'model',
      text:
          'Hola, Eze. Puedo ayudarte a cocinar, organizar el hogar o modificar tu lista del súper. ¿Qué hacemos?',
    ),
  ];
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _send([String? suggestion]) async {
    final text = (suggestion ?? _controller.text).trim();
    if (text.isEmpty || _sending) return;
    _controller.clear();
    setState(() {
      _messages.add(AssistantMessage(role: 'user', text: text));
      _sending = true;
    });
    _scrollToEnd();

    try {
      final members = await _data.householdMembers();
      final shopping = await _data.shoppingList();
      final foodProfile = await FoodProfileService().load();
      final groceryBudget = await GroceryBudgetService().status(foodProfile);
      final reply = await _api.send(
        messages: _messages,
        context: {
          'household_members': members,
          'shopping_list': shopping,
          'food_profile': foodProfile.allowAiAnalysis
              ? foodProfile.toJson()
              : {'ai_analysis': false},
          'monthly_grocery_budget': {
            'mode': groceryBudget.mode,
            'limit_ars': groceryBudget.limit,
            'spent_ars': groceryBudget.spent,
            'remaining_ars': groceryBudget.isUnlimited
                ? null
                : groceryBudget.remaining,
          },
        },
      );
      final changes = <String>[];
      for (final action in reply.actions) {
        if (action.type == 'add_shopping_item') {
          await _data.addShoppingItem(action.value.toString());
          changes.add('Agregado a la lista: ${action.value}');
        } else if (action.type == 'remove_shopping_item') {
          await _data.removeShoppingItem(action.value.toString());
          changes.add('Quitado de la lista: ${action.value}');
        } else if (action.type == 'set_household_size') {
          final size = int.tryParse(action.value.toString());
          if (size != null) {
            await _data.setHouseholdSize(size);
            changes.add('Hogar actualizado a $size personas');
          }
        }
      }
      if (!mounted) return;
      setState(() {
        _messages.add(AssistantMessage(role: 'model', text: reply.text));
        _sending = false;
      });
      if (changes.isNotEmpty) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(changes.join(' · '))));
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _messages.add(
          const AssistantMessage(
            role: 'model',
            text:
                'No pude conectarme en este momento. Verificá que la API local esté encendida y probá otra vez.',
          ),
        );
        _sending = false;
      });
    }
    _scrollToEnd();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cream,
      appBar: AppBar(
        backgroundColor: _cream,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Chef de cocina'),
            Text(
              'Preguntá, organizá y resolvé',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.normal),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
              itemCount: _messages.length + (_sending ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == _messages.length) {
                  return const Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  );
                }
                final message = _messages[index];
                final user = message.role == 'user';
                return Align(
                  alignment: user
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 320),
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 13,
                    ),
                    decoration: BoxDecoration(
                      color: user ? _ink : Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      message.text,
                      style: TextStyle(
                        color: user ? Colors.white : _ink,
                        height: 1.35,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          if (_messages.length == 1)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  ActionChip(
                    label: const Text('Armá una cena para 4'),
                    onPressed: () => _send(
                      'Ahora somos 4. Adaptá el hogar y sugerime una cena.',
                    ),
                  ),
                  const SizedBox(width: 8),
                  ActionChip(
                    label: const Text('Sumá leche a la lista'),
                    onPressed: () =>
                        _send('Agregá leche descremada a mi lista del súper.'),
                  ),
                ],
              ),
            ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    minLines: 1,
                    maxLines: 4,
                    onSubmitted: (_) => _send(),
                    decoration: const InputDecoration(
                      hintText: 'Escribile al asistente…',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _sending ? null : _send,
                  icon: const Icon(Icons.arrow_upward_rounded),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
