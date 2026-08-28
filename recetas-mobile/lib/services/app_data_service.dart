import 'package:shared_preferences/shared_preferences.dart';

class AppDataService {
  static const _membersKey = 'household_members_v1';
  static const _shoppingKey = 'shopping_list_v1';

  Future<List<String>> householdMembers() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getStringList(_membersKey) ?? ['Eze', 'Integrante 2'];
  }

  Future<int> householdSize() async => (await householdMembers()).length;

  Future<void> saveHouseholdMembers(List<String> members) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(_membersKey, members);
  }

  Future<void> setHouseholdSize(int size) async {
    final target = size.clamp(1, 12);
    final members = await householdMembers();
    while (members.length < target) {
      members.add('Integrante ${members.length + 1}');
    }
    if (members.length > target) members.removeRange(target, members.length);
    await saveHouseholdMembers(members);
  }

  Future<List<String>> shoppingList() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getStringList(_shoppingKey) ?? [];
  }

  Future<void> saveShoppingList(List<String> items) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(_shoppingKey, items);
  }

  Future<void> addShoppingItem(String value) async {
    final item = value.trim();
    if (item.isEmpty) return;
    final items = await shoppingList();
    if (!items.any((current) => current.toLowerCase() == item.toLowerCase())) {
      items.add(item);
      await saveShoppingList(items);
    }
  }

  Future<void> removeShoppingItem(String value) async {
    final items = await shoppingList();
    items.removeWhere(
      (item) => item.toLowerCase() == value.trim().toLowerCase(),
    );
    await saveShoppingList(items);
  }

  Future<void> replaceShoppingItem(String previous, String replacement) async {
    final value = replacement.trim();
    if (value.isEmpty) return;
    final items = await shoppingList();
    final index = items.indexWhere(
      (item) => item.toLowerCase() == previous.trim().toLowerCase(),
    );
    if (index < 0) return;
    items[index] = value;
    final unique = <String>[];
    for (final item in items) {
      if (!unique.any(
        (current) => current.toLowerCase() == item.toLowerCase(),
      )) {
        unique.add(item);
      }
    }
    await saveShoppingList(unique);
  }
}
