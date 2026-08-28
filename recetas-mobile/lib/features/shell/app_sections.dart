import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/recipe.dart';
import '../../services/product_scanner_api.dart';
import '../../services/recipe_api.dart';
import '../recipes/my_recipes_screen.dart';
import '../recipes/recipe_detail_screen.dart';

const _ink = Color(0xFF171713);
const _cream = Color(0xFFF7F5EF);
const _accent = Color(0xFFDFFF64);

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key});

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  final _scrollController = ScrollController();
  final List<Recipe> _recipes = [];
  List<String> _categories = const ['Todo'];
  String _query = '';
  String _category = 'Todo';
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  int _page = 0;
  int _lastPage = 1;
  int _total = 0;
  int? _openingRecipeId;
  int _requestToken = 0;
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _load(reset: true);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.extentAfter < 500) _load();
  }

  void _onSearchChanged(String value) {
    _query = value;
    _searchDebounce?.cancel();
    _searchDebounce = Timer(
      const Duration(milliseconds: 350),
      () => _load(reset: true),
    );
  }

  Future<void> _load({bool reset = false}) async {
    if (reset) {
      _requestToken++;
    } else if (_loading || _loadingMore || _page >= _lastPage) {
      return;
    }
    final token = _requestToken;
    final nextPage = reset ? 1 : _page + 1;
    setState(() {
      if (reset) {
        _loading = true;
        _error = null;
      } else {
        _loadingMore = true;
      }
    });
    try {
      final result = await RecipeApi.catalogPage(
        page: nextPage,
        search: _query,
        category: _category == 'Todo' ? null : _category,
      );
      if (!mounted || token != _requestToken) return;
      setState(() {
        if (reset) _recipes.clear();
        _recipes.addAll(result.recipes);
        _page = result.page;
        _lastPage = result.lastPage;
        _total = result.total;
        if (result.categories.isNotEmpty) {
          _categories = ['Todo', ...result.categories];
        }
        _loading = false;
        _loadingMore = false;
      });
    } catch (_) {
      if (!mounted || token != _requestToken) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        _error = 'No pudimos conectarnos con el catálogo local.';
      });
    }
  }

  Future<void> _openRecipe(Recipe preview) async {
    final id = preview.id;
    if (id == null || _openingRecipeId != null) return;
    setState(() => _openingRecipeId = id);
    try {
      final recipe = await RecipeApi.recipe(id);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => RecipeDetailScreen(recipe: recipe),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No pudimos abrir la receta. Probá nuevamente.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _openingRecipeId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: _cream,
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () => _load(reset: true),
          child: ListView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 110),
            children: [
              const SectionHeader(
                eyebrow: 'RECETAS',
                title: 'Encontrá algo\nque te tiente.',
                subtitle: 'Buscá en todas las recetas publicadas del portal.',
              ),
              const SizedBox(height: 24),
              TextField(
                onChanged: _onSearchChanged,
                decoration: InputDecoration(
                  hintText: 'Buscar recetas...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: _categories
                      .map(
                        (category) => Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(category),
                            selected: _category == category,
                            selectedColor: _accent,
                            onSelected: (_) {
                              setState(() => _category = category);
                              _load(reset: true);
                            },
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '$_total recetas',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton.filledTonal(
                    tooltip: 'Actualizar catálogo',
                    onPressed: () => _load(reset: true),
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (_loading && _recipes.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 80),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null && _recipes.isEmpty)
                _CatalogError(message: _error!, onRetry: _load)
              else if (_recipes.isEmpty)
                const EmptyState(
                  icon: Icons.search_off_rounded,
                  title: 'No encontramos recetas',
                  subtitle: 'Probá con otra palabra o categoría.',
                )
              else
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.72,
                  ),
                  itemCount: _recipes.length,
                  itemBuilder: (context, index) {
                    final recipe = _recipes[index];
                    return _RecipeCatalogCard(
                      recipe: recipe,
                      loading: _openingRecipeId == recipe.id,
                      onTap: () => _openRecipe(recipe),
                    );
                  },
                ),
              if (_loadingMore)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 22),
                  child: Center(child: CircularProgressIndicator()),
                ),
              if (_error != null && _recipes.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 18),
                  child: TextButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Reintentar carga'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecipeCatalogCard extends StatelessWidget {
  const _RecipeCatalogCard({
    required this.recipe,
    required this.loading,
    required this.onTap,
  });

  final Recipe recipe;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: loading ? null : onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (recipe.imageUrl != null)
                    Image.network(
                      recipe.imageUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => _RecipeImageFallback(
                        icon: recipe.icon,
                        colors: recipe.colors,
                      ),
                    )
                  else
                    _RecipeImageFallback(
                      icon: recipe.icon,
                      colors: recipe.colors,
                    ),
                  if (loading)
                    const ColoredBox(
                      color: Color(0x88000000),
                      child: Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${recipe.category} · ${recipe.time}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF77756D),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    recipe.title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.12,
                      fontWeight: FontWeight.w800,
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

class _RecipeImageFallback extends StatelessWidget {
  const _RecipeImageFallback({required this.icon, required this.colors});

  final IconData icon;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
      ),
      child: Center(child: Icon(icon, color: Colors.white, size: 52)),
    );
  }
}

class _CatalogError extends StatelessWidget {
  const _CatalogError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 70),
      child: Column(
        children: [
          const Icon(Icons.cloud_off_rounded, size: 52),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Reintentar'),
          ),
        ],
      ),
    );
  }
}

class PantryScreen extends StatefulWidget {
  const PantryScreen({super.key});

  @override
  State<PantryScreen> createState() => _PantryScreenState();
}

class _PantryScreenState extends State<PantryScreen> {
  static const _storageKey = 'pantry_items_v1';
  final List<_PantryItem> _items = [
    _PantryItem('Pechuga de pollo', '500 g', 'Heladera', 2),
    _PantryItem('Huevos', '8 unidades', 'Heladera', 9),
    _PantryItem('Arroz largo fino', '750 g', 'Alacena', 120),
    _PantryItem('Tomates', '4 unidades', 'Heladera', 3),
    _PantryItem('Queso rallado', '120 g', 'Heladera', 5),
  ];
  bool _scanning = false;

  @override
  void initState() {
    super.initState();
    _loadPantry();
  }

  Future<void> _loadPantry() async {
    final preferences = await SharedPreferences.getInstance();
    final encoded = preferences.getString(_storageKey);
    if (encoded == null || !mounted) return;
    final stored = (jsonDecode(encoded) as List<dynamic>)
        .map((item) => _PantryItem.fromJson(item as Map<String, dynamic>))
        .toList();
    setState(() {
      _items
        ..clear()
        ..addAll(stored);
    });
  }

  Future<void> _savePantry() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      _storageKey,
      jsonEncode(_items.map((item) => item.toJson()).toList()),
    );
  }

  Future<void> _addItem() async {
    var itemName = '';
    var itemAmount = '';
    var location = 'Alacena';
    var locationWasChosen = false;
    final result = await showModalBottomSheet<_PantryItem>(
      context: context,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            22,
            24,
            22,
            MediaQuery.viewInsetsOf(context).bottom + 22,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Agregar a la despensa',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 20),
              TextField(
                onChanged: (value) {
                  itemName = value;
                  if (!locationWasChosen) {
                    setSheetState(() {
                      location = _suggestLocation(value);
                    });
                  }
                },
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Ingrediente',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                onChanged: (value) => itemAmount = value,
                decoration: const InputDecoration(
                  labelText: 'Cantidad',
                  hintText: 'Ej: 500 g o 2 unidades',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: ValueKey(location),
                initialValue: location,
                decoration: const InputDecoration(
                  labelText: 'Dónde lo guardás',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'Heladera', child: Text('Heladera')),
                  DropdownMenuItem(value: 'Alacena', child: Text('Alacena')),
                  DropdownMenuItem(value: 'Freezer', child: Text('Freezer')),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  setSheetState(() {
                    location = value;
                    locationWasChosen = true;
                  });
                },
              ),
              const SizedBox(height: 8),
              Text(
                'Sugerimos $location según el ingrediente. Podés cambiarlo.',
                style: const TextStyle(color: Color(0xFF77756D), fontSize: 12),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () {
                  if (itemName.trim().isEmpty) return;
                  Navigator.of(context).pop(
                    _PantryItem(
                      itemName.trim(),
                      itemAmount.trim().isEmpty
                          ? 'Sin cantidad'
                          : itemAmount.trim(),
                      location,
                      _defaultDays(location),
                    ),
                  );
                },
                child: const Text('Guardar ingrediente'),
              ),
            ],
          ),
        ),
      ),
    );
    if (result != null && mounted) await _acceptItem(result);
  }

  Future<void> _acceptItem(_PantryItem result) async {
    final existingIndex = _items.indexWhere(
      (item) =>
          _canonicalIngredient(item.name) == _canonicalIngredient(result.name),
    );
    if (existingIndex == -1) {
      setState(() => _items.insert(0, result));
      await _savePantry();
      return;
    }

    final existing = _items[existingIndex];
    final combinedAmount = _sumAmounts(existing.amount, result.amount);
    final action = await showDialog<_DuplicateAction>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Este ingrediente ya está cargado'),
        content: Text(
          combinedAmount == null
              ? 'Ya tenés ${existing.amount} de ${existing.name}. Las cantidades no usan la misma unidad: ¿querés guardarlo aparte?'
              : 'Ya tenés ${existing.amount} de ${existing.name}. ¿Sumamos ${result.amount} o lo guardamos aparte?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, _DuplicateAction.cancel),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, _DuplicateAction.separate),
            child: const Text('Guardar aparte'),
          ),
          if (combinedAmount != null)
            FilledButton(
              onPressed: () => Navigator.pop(context, _DuplicateAction.add),
              child: const Text('Sumar cantidades'),
            ),
        ],
      ),
    );

    if (!mounted || action == null || action == _DuplicateAction.cancel) return;
    setState(() {
      if (action == _DuplicateAction.separate) {
        _items.insert(0, result);
      } else {
        _items[existingIndex] = _PantryItem(
          existing.name,
          combinedAmount!,
          result.location,
          existing.days < result.days ? existing.days : result.days,
        );
      }
    });
    await _savePantry();
  }

  Future<void> _scanItem() async {
    final image = await ImagePicker().pickImage(
      source: ImageSource.camera,
      maxWidth: 1024,
      imageQuality: 72,
    );
    if (image == null || !mounted) return;
    setState(() => _scanning = true);
    try {
      final scanned = await ProductScannerApi().scan(image);
      if (!mounted) return;
      final result = await _confirmScannedProduct(scanned);
      if (result != null && mounted) await _acceptItem(result);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No pudimos reconocer el producto. Podés cargarlo manualmente.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<_PantryItem?> _confirmScannedProduct(ScannedProduct scanned) async {
    final name = TextEditingController(text: scanned.name);
    final amount = TextEditingController(text: scanned.amount);
    final days = TextEditingController(
      text: scanned.expirationDays?.toString() ?? '',
    );
    var location = ['Heladera', 'Alacena', 'Freezer'].contains(scanned.location)
        ? scanned.location
        : _suggestLocation(scanned.name);
    final result = await showModalBottomSheet<_PantryItem>(
      context: context,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            22,
            24,
            22,
            MediaQuery.viewInsetsOf(context).bottom + 22,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Confirmá el producto',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 6),
                Text(
                  scanned.confidence >= 0.75
                      ? 'Producto reconocido con buena confianza. Revisalo antes de guardar.'
                      : 'La foto no fue totalmente clara. Revisá todos los datos.',
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: name,
                  decoration: const InputDecoration(
                    labelText: 'Ingrediente',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: amount,
                  decoration: const InputDecoration(
                    labelText: 'Cantidad',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: location,
                  decoration: const InputDecoration(
                    labelText: 'Dónde lo guardás',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'Heladera',
                      child: Text('Heladera'),
                    ),
                    DropdownMenuItem(value: 'Alacena', child: Text('Alacena')),
                    DropdownMenuItem(value: 'Freezer', child: Text('Freezer')),
                  ],
                  onChanged: (value) =>
                      setSheetState(() => location = value ?? location),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: days,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Días hasta el vencimiento',
                    hintText: 'Dejalo vacío si no lo sabés',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: () {
                    if (name.text.trim().isEmpty) return;
                    Navigator.pop(
                      context,
                      _PantryItem(
                        name.text.trim(),
                        amount.text.trim().isEmpty
                            ? 'Sin cantidad'
                            : amount.text.trim(),
                        location,
                        int.tryParse(days.text) ?? _defaultDays(location),
                      ),
                    );
                  },
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Confirmar y agregar'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    name.dispose();
    amount.dispose();
    days.dispose();
    return result;
  }

  Future<void> _editItem(_PantryItem item) async {
    final name = TextEditingController(text: item.name);
    final amount = TextEditingController(text: item.amount);
    final days = TextEditingController(text: item.days.toString());
    var location = item.location;
    final result = await showDialog<_PantryEditResult>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Editar ingrediente'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Ingrediente'),
                ),
                TextField(
                  controller: amount,
                  decoration: const InputDecoration(labelText: 'Cantidad'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: location,
                  decoration: const InputDecoration(labelText: 'Ubicación'),
                  items: const [
                    DropdownMenuItem(
                      value: 'Heladera',
                      child: Text('Heladera'),
                    ),
                    DropdownMenuItem(value: 'Alacena', child: Text('Alacena')),
                    DropdownMenuItem(value: 'Freezer', child: Text('Freezer')),
                  ],
                  onChanged: (value) =>
                      setDialogState(() => location = value ?? location),
                ),
                TextField(
                  controller: days,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Días hasta el vencimiento',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton.icon(
              onPressed: () =>
                  Navigator.pop(context, const _PantryEditResult(delete: true)),
              icon: const Icon(Icons.delete_outline_rounded),
              label: const Text('Eliminar'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                if (name.text.trim().isEmpty) return;
                Navigator.pop(
                  context,
                  _PantryEditResult(
                    item: _PantryItem(
                      name.text.trim(),
                      amount.text.trim().isEmpty
                          ? 'Sin cantidad'
                          : amount.text.trim(),
                      location,
                      int.tryParse(days.text) ?? item.days,
                    ),
                  ),
                );
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    amount.dispose();
    days.dispose();
    if (result == null || !mounted) return;
    setState(() {
      final index = _items.indexOf(item);
      if (index == -1) return;
      if (result.delete) {
        _items.removeAt(index);
      } else if (result.item != null) {
        _items[index] = result.item!;
      }
    });
    await _savePantry();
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
            SectionHeader(
              eyebrow: 'TU DESPENSA',
              title: 'Sabemos con qué\ncontás.',
              subtitle:
                  '${_items.length} ingredientes registrados para recomendarte mejor.',
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _addItem,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(54),
                      backgroundColor: _ink,
                    ),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Agregar ingrediente'),
                  ),
                ),
                const SizedBox(width: 10),
                IconButton.filledTonal(
                  tooltip: 'Escanear producto con la cámara',
                  onPressed: _scanning ? null : _scanItem,
                  icon: _scanning
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.add_a_photo_outlined),
                ),
              ],
            ),
            const SizedBox(height: 28),
            const Text(
              'Estado de tus ingredientes',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            const Text(
              'Mantené presionado un ingrediente para editarlo o eliminarlo.',
              style: TextStyle(fontSize: 12, color: Color(0xFF77756D)),
            ),
            const SizedBox(height: 10),
            ..._items.map(
              (item) => Dismissible(
                key: ValueKey('${item.name}-${item.amount}'),
                direction: DismissDirection.endToStart,
                background: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.only(right: 20),
                  alignment: Alignment.centerRight,
                  decoration: BoxDecoration(
                    color: Colors.red.shade400,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Icon(
                    Icons.delete_outline_rounded,
                    color: Colors.white,
                  ),
                ),
                onDismissed: (_) async {
                  setState(() => _items.remove(item));
                  await _savePantry();
                },
                child: GestureDetector(
                  onLongPress: () => _editItem(item),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFE8E5DC)),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: item.days <= 3
                              ? const Color(0xFFFFE0C2)
                              : const Color(0xFFEAF2DC),
                          child: Icon(
                            item.days <= 3
                                ? Icons.schedule_rounded
                                : Icons.check_rounded,
                            color: _ink,
                          ),
                        ),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${item.amount} · ${item.location}',
                                style: const TextStyle(
                                  color: Color(0xFF77756D),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 92,
                          child: Text(
                            _expiryLabel(item.days),
                            textAlign: TextAlign.end,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: item.days <= 3
                                  ? const Color(0xFFB65C28)
                                  : const Color(0xFF547D39),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PantryItem {
  _PantryItem(this.name, this.amount, this.location, this.days);
  final String name;
  final String amount;
  final String location;
  final int days;

  Map<String, dynamic> toJson() => {
    'name': name,
    'amount': amount,
    'location': location,
    'days': days,
  };

  factory _PantryItem.fromJson(Map<String, dynamic> json) => _PantryItem(
    json['name'] as String? ?? '',
    json['amount'] as String? ?? 'Sin cantidad',
    json['location'] as String? ?? 'Alacena',
    json['days'] as int? ?? 30,
  );
}

class _PantryEditResult {
  const _PantryEditResult({this.item, this.delete = false});
  final _PantryItem? item;
  final bool delete;
}

String _expiryLabel(int days) {
  if (days <= 0) return 'Vence hoy';
  if (days == 1) return 'Vence mañana';
  return 'Vence en $days días';
}

enum _DuplicateAction { cancel, separate, add }

String _canonicalIngredient(String value) {
  var normalized = value
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u');
  const plurals = {
    'pechugas': 'pechuga',
    'huevos': 'huevo',
    'tomates': 'tomate',
    'papas': 'papa',
    'cebollas': 'cebolla',
    'zanahorias': 'zanahoria',
  };
  for (final entry in plurals.entries) {
    normalized = normalized.replaceAll(
      RegExp('\\b${entry.key}\\b'),
      entry.value,
    );
  }
  return normalized;
}

String _suggestLocation(String ingredient) {
  final name = _canonicalIngredient(ingredient);
  const freezerWords = ['congelado', 'helado'];
  const coldWords = [
    'pollo',
    'carne',
    'pescado',
    'huevo',
    'queso',
    'leche',
    'yogur',
    'crema',
    'manteca',
    'fiambre',
    'tomate',
    'verdura',
  ];
  if (freezerWords.any(name.contains)) return 'Freezer';
  if (coldWords.any(name.contains)) return 'Heladera';
  return 'Alacena';
}

int _defaultDays(String location) {
  if (location == 'Heladera') return 5;
  if (location == 'Freezer') return 90;
  return 30;
}

String? _sumAmounts(String first, String second) {
  final left = _ParsedAmount.tryParse(first);
  final right = _ParsedAmount.tryParse(second);
  if (left == null || right == null || left.kind != right.kind) return null;
  final total = left.baseValue + right.baseValue;
  return _formatAmount(total, left.kind);
}

String _formatAmount(double value, String kind) {
  if (kind == 'weight') {
    if (value >= 1000) return '${_cleanNumber(value / 1000)} kg';
    return '${_cleanNumber(value)} g';
  }
  if (kind == 'volume') {
    if (value >= 1000) return '${_cleanNumber(value / 1000)} l';
    return '${_cleanNumber(value)} ml';
  }
  return '${_cleanNumber(value)} unidades';
}

String _cleanNumber(double value) {
  if (value == value.roundToDouble()) return value.toInt().toString();
  return value
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceAll('.', ',');
}

class _ParsedAmount {
  const _ParsedAmount(this.baseValue, this.kind);

  final double baseValue;
  final String kind;

  static _ParsedAmount? tryParse(String value) {
    final match = RegExp(r'^\s*([\d.,]+)\s*([a-zA-Záéíóú]+)').firstMatch(value);
    if (match == null) return null;
    final amount = double.tryParse(match.group(1)!.replaceAll(',', '.'));
    if (amount == null) return null;
    final unit = match.group(2)!.toLowerCase();
    if (unit == 'kg') return _ParsedAmount(amount * 1000, 'weight');
    if (unit == 'g' || unit.startsWith('gram')) {
      return _ParsedAmount(amount, 'weight');
    }
    if (unit == 'l' || unit.startsWith('litro')) {
      return _ParsedAmount(amount * 1000, 'volume');
    }
    if (unit == 'ml') return _ParsedAmount(amount, 'volume');
    if (unit == 'u' || unit.startsWith('unidad')) {
      return _ParsedAmount(amount, 'count');
    }
    return null;
  }
}

class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key, this.initialView = 'month'});

  final String initialView;

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  static const _storageKey = 'meal_plan_v1';
  static const _slotsStorageKey = 'meal_plan_slots_v1';
  static const _mealMoments = [
    'Desayuno',
    'Colación de mañana',
    'Almuerzo',
    'Media tarde',
    'Colación de tarde',
    'Cena',
  ];
  late _CalendarView _view;
  DateTime _selectedDate = DateTime.now();
  DateTime _visibleMonth = DateTime(DateTime.now().year, DateTime.now().month);
  final Map<String, List<_PlanMeal>> _meals = {};
  final Map<String, List<String>> _plannedSlots = {};

  @override
  void initState() {
    super.initState();
    _view = switch (widget.initialView) {
      'day' => _CalendarView.day,
      'week' => _CalendarView.week,
      _ => _CalendarView.month,
    };
    _loadPlan();
  }

  Future<void> _loadPlan() async {
    final preferences = await SharedPreferences.getInstance();
    final encoded = preferences.getString(_storageKey);
    final encodedSlots = preferences.getString(_slotsStorageKey);
    if (!mounted) return;
    setState(() {
      if (encoded != null) {
        final stored = jsonDecode(encoded) as Map<String, dynamic>;
        _meals
          ..clear()
          ..addAll(
            stored.map(
              (date, meals) => MapEntry(
                date,
                (meals as List<dynamic>)
                    .map(
                      (meal) =>
                          _PlanMeal.fromJson(meal as Map<String, dynamic>),
                    )
                    .toList(),
              ),
            ),
          );
      }
      if (encodedSlots != null) {
        final storedSlots = jsonDecode(encodedSlots) as Map<String, dynamic>;
        _plannedSlots
          ..clear()
          ..addAll(
            storedSlots.map(
              (date, slots) => MapEntry(
                date,
                (slots as List<dynamic>)
                    .map((slot) => _normalizeMealMoment(slot as String))
                    .toList(),
              ),
            ),
          );
      }
    });
  }

  Future<void> _savePlan() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      _storageKey,
      jsonEncode(
        _meals.map(
          (date, meals) =>
              MapEntry(date, meals.map((meal) => meal.toJson()).toList()),
        ),
      ),
    );
  }

  Future<void> _savePlannedSlots() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_slotsStorageKey, jsonEncode(_plannedSlots));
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
            const SectionHeader(
              eyebrow: 'ORGANIZAR',
              title: 'Tu calendario,\na tu manera.',
              subtitle: 'Organizá tus comidas por mes, semana o día.',
            ),
            const SizedBox(height: 22),
            SegmentedButton<_CalendarView>(
              segments: const [
                ButtonSegment(
                  value: _CalendarView.month,
                  icon: Icon(Icons.calendar_view_month_rounded),
                  label: Text('Mes'),
                ),
                ButtonSegment(
                  value: _CalendarView.week,
                  icon: Icon(Icons.calendar_view_week_rounded),
                  label: Text('Semana'),
                ),
                ButtonSegment(
                  value: _CalendarView.day,
                  icon: Icon(Icons.calendar_view_day_rounded),
                  label: Text('Día'),
                ),
              ],
              selected: {_view},
              onSelectionChanged: (value) =>
                  setState(() => _view = value.first),
              showSelectedIcon: false,
            ),
            const SizedBox(height: 20),
            _CalendarNavigator(
              title: _periodTitle,
              onPrevious: () => _movePeriod(-1),
              onNext: () => _movePeriod(1),
              onToday: _goToToday,
            ),
            const SizedBox(height: 18),
            _PlanSetupCard(
              periodLabel: _setupPeriodLabel,
              onPressed: _showPlanSetup,
            ),
            const SizedBox(height: 18),
            if (_view == _CalendarView.month) _buildMonth(context),
            if (_view == _CalendarView.week) _buildWeek(context),
            if (_view == _CalendarView.day)
              _buildAgenda(context, _selectedDate),
          ],
        ),
      ),
    );
  }

  String get _periodTitle {
    if (_view == _CalendarView.month) {
      return '${_monthName(_visibleMonth.month)} ${_visibleMonth.year}';
    }
    if (_view == _CalendarView.day) return _longDate(_selectedDate);
    final start = _startOfWeek(_selectedDate);
    final end = start.add(const Duration(days: 6));
    return '${start.day} ${_shortMonth(start.month)} – ${end.day} ${_shortMonth(end.month)}';
  }

  String get _setupPeriodLabel {
    switch (_view) {
      case _CalendarView.month:
        return 'este mes';
      case _CalendarView.week:
        return 'esta semana';
      case _CalendarView.day:
        return 'este día';
    }
  }

  void _movePeriod(int direction) {
    setState(() {
      if (_view == _CalendarView.month) {
        _visibleMonth = DateTime(
          _visibleMonth.year,
          _visibleMonth.month + direction,
        );
        _selectedDate = _visibleMonth;
      } else if (_view == _CalendarView.week) {
        _selectedDate = _selectedDate.add(Duration(days: 7 * direction));
        _visibleMonth = DateTime(_selectedDate.year, _selectedDate.month);
      } else {
        _selectedDate = _selectedDate.add(Duration(days: direction));
        _visibleMonth = DateTime(_selectedDate.year, _selectedDate.month);
      }
    });
  }

  void _goToToday() {
    final now = DateTime.now();
    setState(() {
      _selectedDate = DateTime(now.year, now.month, now.day);
      _visibleMonth = DateTime(now.year, now.month);
    });
  }

  Widget _buildMonth(BuildContext context) {
    final first = _visibleMonth;
    final leading = first.weekday - 1;
    final totalDays = DateTime(first.year, first.month + 1, 0).day;
    return Column(
      children: [
        Row(
          children: const ['L', 'M', 'X', 'J', 'V', 'S', 'D']
              .map(
                (day) => Expanded(
                  child: Center(
                    child: Text(
                      day,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF77756D),
                      ),
                    ),
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
          ),
          itemCount: leading + totalDays,
          itemBuilder: (context, index) {
            if (index < leading) return const SizedBox.shrink();
            final date = DateTime(first.year, first.month, index - leading + 1);
            final selected = _sameDay(date, _selectedDate);
            final hasMeals = (_meals[_dateKey(date)] ?? []).isNotEmpty;
            return InkWell(
              onTap: () => setState(() => _selectedDate = date),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                decoration: BoxDecoration(
                  color: selected ? _accent : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: selected ? _ink : const Color(0xFFE8E5DC),
                  ),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Text(
                      '${date.day}',
                      style: TextStyle(
                        fontWeight: selected
                            ? FontWeight.w900
                            : FontWeight.w600,
                      ),
                    ),
                    if (hasMeals)
                      const Positioned(
                        bottom: 5,
                        child: CircleAvatar(radius: 3, backgroundColor: _ink),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 22),
        _buildAgenda(context, _selectedDate),
      ],
    );
  }

  Widget _buildWeek(BuildContext context) {
    final start = _startOfWeek(_selectedDate);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 78,
          child: Row(
            children: List.generate(7, (index) {
              final date = start.add(Duration(days: index));
              final selected = _sameDay(date, _selectedDate);
              final hasMeals = (_meals[_dateKey(date)] ?? []).isNotEmpty;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: InkWell(
                    onTap: () => setState(() => _selectedDate = date),
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      decoration: BoxDecoration(
                        color: selected ? _accent : Colors.white,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            _weekdayLetter(date.weekday),
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            '${date.day}',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          if (hasMeals)
                            const CircleAvatar(
                              radius: 3,
                              backgroundColor: _ink,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: 20),
        _buildAgenda(context, _selectedDate),
      ],
    );
  }

  Widget _buildAgenda(BuildContext context, DateTime date) {
    final meals = _meals[_dateKey(date)] ?? [];
    final plannedSlots = _plannedSlots[_dateKey(date)] ?? const <String>[];
    final agenda = _buildAgendaItems(context, date, meals, plannedSlots);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Plan del día',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Text(
                    _longDate(date),
                    style: const TextStyle(color: Color(0xFF77756D)),
                  ),
                ],
              ),
            ),
            FilledButton.icon(
              onPressed: () => _addMeal(date),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Comida'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (agenda.isEmpty)
          const EmptyState(
            icon: Icons.calendar_today_outlined,
            title: 'Todavía no planificaste este día',
            subtitle:
                'Armá el día completo o elegí desayuno, almuerzo, media tarde y cena.',
          )
        else
          ...agenda,
      ],
    );
  }

  List<Widget> _buildAgendaItems(
    BuildContext context,
    DateTime date,
    List<_PlanMeal> meals,
    List<String> plannedSlots,
  ) {
    final widgets = <Widget>[];
    final renderedMealIndexes = <int>{};

    for (final moment in _mealMoments) {
      final mealIndex = meals.indexWhere(
        (meal) => _normalizeMealMoment(meal.type) == moment,
      );
      if (mealIndex >= 0) {
        renderedMealIndexes.add(mealIndex);
        widgets.add(_mealCard(date, mealIndex, meals[mealIndex]));
      } else if (plannedSlots.contains(moment)) {
        widgets.add(_emptyMealSlot(date, moment));
      }
    }

    for (final entry in meals.indexed) {
      if (!renderedMealIndexes.contains(entry.$1)) {
        widgets.add(_mealCard(date, entry.$1, entry.$2));
      }
    }
    return widgets;
  }

  Widget _mealCard(DateTime date, int index, _PlanMeal meal) {
    return InkWell(
      onTap: () => _editMeal(date, index, meal),
      onLongPress: () => _editMeal(date, index, meal),
      borderRadius: BorderRadius.circular(19),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(19),
        ),
        child: Row(
          children: [
            Container(
              width: 8,
              height: 50,
              decoration: BoxDecoration(
                color: index.isEven
                    ? const Color(0xFFE67752)
                    : const Color(0xFF66845D),
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _normalizeMealMoment(meal.type).toUpperCase(),
                    style: const TextStyle(
                      fontSize: 10,
                      letterSpacing: 1,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF77756D),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    meal.title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Cambiar receta',
                    style: TextStyle(
                      color: Color(0xFF587A4E),
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Cambiar receta',
              onPressed: () => _editMeal(date, index, meal),
              icon: const Icon(Icons.edit_outlined),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyMealSlot(DateTime date, String moment) {
    return InkWell(
      onTap: () => _addMeal(date, initialType: moment),
      borderRadius: BorderRadius.circular(19),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(19),
          border: Border.all(color: const Color(0xFFDAD7CC)),
        ),
        child: Row(
          children: [
            const CircleAvatar(
              backgroundColor: Color(0xFFF0F4DF),
              foregroundColor: _ink,
              child: Icon(Icons.add_rounded),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    moment.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 10,
                      letterSpacing: 1,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF77756D),
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Elegir receta',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded),
          ],
        ),
      ),
    );
  }

  Future<void> _addMeal(DateTime date, {String? initialType}) async {
    final result = await _showMealDialog(initialType: initialType);
    if (result?.meal == null || !mounted) return;
    setState(
      () => _meals.putIfAbsent(_dateKey(date), () => []).add(result!.meal!),
    );
    await _savePlan();
  }

  Future<void> _editMeal(DateTime date, int index, _PlanMeal meal) async {
    final result = await _showMealDialog(initial: meal, allowDelete: true);
    if (!mounted || result == null) return;
    setState(() {
      final meals = _meals[_dateKey(date)] ?? [];
      if (result.delete) {
        meals.removeAt(index);
      } else if (result.meal != null) {
        meals[index] = result.meal!;
      }
    });
    await _savePlan();
  }

  Future<_MealDialogResult?> _showMealDialog({
    _PlanMeal? initial,
    String? initialType,
    bool allowDelete = false,
  }) async {
    final title = TextEditingController(text: initial?.title ?? '');
    var type = _normalizeMealMoment(initial?.type ?? initialType ?? 'Cena');
    final result = await showDialog<_MealDialogResult>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(initial == null ? 'Agregar comida' : 'Cambiar receta'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: type,
                decoration: const InputDecoration(labelText: 'Momento'),
                items: _mealMoments
                    .map(
                      (value) =>
                          DropdownMenuItem(value: value, child: Text(value)),
                    )
                    .toList(),
                onChanged: (value) =>
                    setDialogState(() => type = value ?? type),
              ),
              TextField(
                controller: title,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: '¿Qué vas a cocinar?',
                  helperText: 'Escribí el nombre de la nueva receta.',
                ),
              ),
            ],
          ),
          actions: [
            if (allowDelete)
              TextButton.icon(
                onPressed: () => Navigator.pop(
                  context,
                  const _MealDialogResult(delete: true),
                ),
                icon: const Icon(Icons.delete_outline_rounded),
                label: const Text('Eliminar'),
              ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                if (title.text.trim().isEmpty) return;
                Navigator.pop(
                  context,
                  _MealDialogResult(meal: _PlanMeal(type, title.text.trim())),
                );
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
    title.dispose();
    return result;
  }

  Future<void> _showPlanSetup() async {
    var selectionMode = _PlanSelectionMode.fullDay;
    final selectedMoments = <String>{};
    final configured = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final canContinue =
              selectionMode == _PlanSelectionMode.fullDay ||
              selectedMoments.isNotEmpty;
          return Container(
            padding: EdgeInsets.fromLTRB(
              22,
              12,
              22,
              24 + MediaQuery.paddingOf(context).bottom,
            ),
            decoration: const BoxDecoration(
              color: _cream,
              borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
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
                const SizedBox(height: 24),
                const Text(
                  '¿Qué comidas querés planificar?',
                  style: TextStyle(
                    fontSize: 26,
                    height: 1.08,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.6,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Lo vamos a preparar para $_setupPeriodLabel.',
                  style: const TextStyle(color: Color(0xFF68675F)),
                ),
                const SizedBox(height: 20),
                _PlanModeTile(
                  selected: selectionMode == _PlanSelectionMode.fullDay,
                  icon: Icons.wb_sunny_outlined,
                  title: 'Todo el día',
                  subtitle:
                      'Desayuno, colaciones, almuerzo, media tarde y cena.',
                  onTap: () => setSheetState(
                    () => selectionMode = _PlanSelectionMode.fullDay,
                  ),
                ),
                const SizedBox(height: 10),
                _PlanModeTile(
                  selected: selectionMode == _PlanSelectionMode.custom,
                  icon: Icons.tune_rounded,
                  title: 'Elegir manualmente',
                  subtitle: 'Marcá solamente las comidas que necesitás.',
                  onTap: () => setSheetState(
                    () => selectionMode = _PlanSelectionMode.custom,
                  ),
                ),
                if (selectionMode == _PlanSelectionMode.custom) ...[
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _mealMoments.map((moment) {
                      return FilterChip(
                        label: Text(moment),
                        selected: selectedMoments.contains(moment),
                        selectedColor: _accent,
                        checkmarkColor: _ink,
                        onSelected: (selected) => setSheetState(() {
                          if (selected) {
                            selectedMoments.add(moment);
                          } else {
                            selectedMoments.remove(moment);
                          }
                        }),
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: 22),
                FilledButton.icon(
                  onPressed: canContinue
                      ? () => Navigator.pop(sheetContext, true)
                      : null,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                    backgroundColor: _ink,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: Text('Preparar $_setupPeriodLabel'),
                ),
              ],
            ),
          );
        },
      ),
    );
    if (configured != true || !mounted) return;

    final moments = selectionMode == _PlanSelectionMode.fullDay
        ? _mealMoments
        : _mealMoments.where(selectedMoments.contains).toList();
    final dates = _datesInCurrentPeriod;
    setState(() {
      for (final date in dates) {
        _plannedSlots[_dateKey(date)] = List<String>.from(moments);
      }
    });
    await _savePlannedSlots();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Plan preparado para ${dates.length == 1 ? 'este día' : '${dates.length} días'}. Ahora elegí las recetas.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  List<DateTime> get _datesInCurrentPeriod {
    if (_view == _CalendarView.day) return [_selectedDate];
    if (_view == _CalendarView.week) {
      final start = _startOfWeek(_selectedDate);
      return List.generate(7, (index) => start.add(Duration(days: index)));
    }
    final days = DateTime(_visibleMonth.year, _visibleMonth.month + 1, 0).day;
    return List.generate(
      days,
      (index) => DateTime(_visibleMonth.year, _visibleMonth.month, index + 1),
    );
  }
}

enum _CalendarView { month, week, day }

enum _PlanSelectionMode { fullDay, custom }

String _normalizeMealMoment(String value) =>
    value == 'Merienda' ? 'Media tarde' : value;

class _PlanSetupCard extends StatelessWidget {
  const _PlanSetupCard({required this.periodLabel, required this.onPressed});

  final String periodLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _ink,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          const CircleAvatar(
            radius: 24,
            backgroundColor: _accent,
            foregroundColor: _ink,
            child: Icon(Icons.auto_awesome_rounded),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Armá tu plan alimentario',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Todo el día o sólo las comidas que elijas.',
                  style: TextStyle(color: Colors.white70, height: 1.3),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            tooltip: 'Configurar $periodLabel',
            onPressed: onPressed,
            style: IconButton.styleFrom(
              backgroundColor: _accent,
              foregroundColor: _ink,
            ),
            icon: const Icon(Icons.arrow_forward_rounded),
          ),
        ],
      ),
    );
  }
}

class _PlanModeTile extends StatelessWidget {
  const _PlanModeTile({
    required this.selected,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? const Color(0xFFF0F6D7) : Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? _ink : const Color(0xFFDAD7CC),
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(icon),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: Color(0xFF68675F),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlanMeal {
  const _PlanMeal(this.type, this.title);
  final String type;
  final String title;

  Map<String, String> toJson() => {'type': type, 'title': title};

  factory _PlanMeal.fromJson(Map<String, dynamic> json) => _PlanMeal(
    json['type'] as String? ?? 'Cena',
    json['title'] as String? ?? '',
  );
}

class _MealDialogResult {
  const _MealDialogResult({this.meal, this.delete = false});
  final _PlanMeal? meal;
  final bool delete;
}

class _CalendarNavigator extends StatelessWidget {
  const _CalendarNavigator({
    required this.title,
    required this.onPrevious,
    required this.onNext,
    required this.onToday,
  });
  final String title;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onToday;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          onPressed: onPrevious,
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Expanded(
          child: InkWell(
            onTap: onToday,
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
            ),
          ),
        ),
        IconButton(
          onPressed: onNext,
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ],
    );
  }
}

DateTime _startOfWeek(DateTime date) => DateTime(
  date.year,
  date.month,
  date.day,
).subtract(Duration(days: date.weekday - 1));
bool _sameDay(DateTime first, DateTime second) =>
    first.year == second.year &&
    first.month == second.month &&
    first.day == second.day;
String _dateKey(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
String _weekdayLetter(int weekday) =>
    const ['L', 'M', 'X', 'J', 'V', 'S', 'D'][weekday - 1];
String _monthName(int month) => const [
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
String _shortMonth(int month) => const [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic',
][month - 1];
String _longDate(DateTime date) =>
    '${const ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'][date.weekday - 1]} ${date.day} de ${_monthName(date.month)}';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _vegetarian = false;
  bool _notifications = true;
  bool _useLeftovers = true;
  String _budget = 'Moderado';

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: _cream,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 110),
          children: [
            const SectionHeader(
              eyebrow: 'TU PERFIL',
              title: 'Cocinamos\na tu manera.',
              subtitle: 'Estas preferencias afinan cada recomendación.',
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: _ink,
                borderRadius: BorderRadius.circular(23),
              ),
              child: const Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: _accent,
                    child: Text(
                      'EZ',
                      style: TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.w900,
                      ),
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
                          'Hogar de 2 personas',
                          style: TextStyle(color: Colors.white60),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: Colors.white),
                ],
              ),
            ),
            const SizedBox(height: 28),
            const Text(
              'PREFERENCIAS',
              style: TextStyle(
                fontSize: 11,
                letterSpacing: 1.3,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              title: const Text('Opciones vegetarianas'),
              subtitle: const Text('Incluirlas en las recomendaciones'),
              value: _vegetarian,
              onChanged: (value) => setState(() => _vegetarian = value),
              contentPadding: EdgeInsets.zero,
            ),
            SwitchListTile(
              title: const Text('Aprovechar sobrantes'),
              subtitle: const Text('Priorizar lo que quedó de otras comidas'),
              value: _useLeftovers,
              onChanged: (value) => setState(() => _useLeftovers = value),
              contentPadding: EdgeInsets.zero,
            ),
            SwitchListTile(
              title: const Text('Recordatorios'),
              subtitle: const Text('Plan semanal e ingredientes por vencer'),
              value: _notifications,
              onChanged: (value) => setState(() => _notifications = value),
              contentPadding: EdgeInsets.zero,
            ),
            const Divider(height: 36),
            const Text(
              'PRESUPUESTO HABITUAL',
              style: TextStyle(
                fontSize: 11,
                letterSpacing: 1.3,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 14),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'Económico', label: Text('Económico')),
                ButtonSegment(value: 'Moderado', label: Text('Moderado')),
                ButtonSegment(value: 'Premium', label: Text('Premium')),
              ],
              selected: {_budget},
              onSelectionChanged: (value) =>
                  setState(() => _budget = value.first),
              showSelectedIcon: false,
            ),
            const SizedBox(height: 28),
            const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.group_outlined),
              title: Text('Integrantes del hogar'),
              subtitle: Text('2 personas · porciones personalizadas'),
              trailing: Icon(Icons.chevron_right_rounded),
            ),
            const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.health_and_safety_outlined),
              title: Text('Alergias y restricciones'),
              subtitle: Text('Ninguna configurada'),
              trailing: Icon(Icons.chevron_right_rounded),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.menu_book_outlined),
              title: const Text('Mis recetas'),
              subtitle: const Text('Creá, guardá o compartí tus recetas'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const MyRecipesScreen()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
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
            letterSpacing: 1.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        Text(title, style: Theme.of(context).textTheme.displaySmall),
        const SizedBox(height: 12),
        Text(subtitle, style: Theme.of(context).textTheme.bodyLarge),
      ],
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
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
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        children: [
          Icon(icon, size: 42, color: const Color(0xFF77756D)),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF77756D)),
          ),
        ],
      ),
    );
  }
}
