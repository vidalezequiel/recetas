import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/food_profile.dart';

class GroceryPurchase {
  const GroceryPurchase({
    required this.id,
    required this.createdAt,
    required this.store,
    required this.tier,
    required this.amount,
  });

  factory GroceryPurchase.fromJson(Map<String, dynamic> json) =>
      GroceryPurchase(
        id: json['id'] as String,
        createdAt: DateTime.parse(json['created_at'] as String),
        store: json['store'] as String,
        tier: json['tier'] as String,
        amount: (json['amount'] as num).toDouble(),
      );

  final String id;
  final DateTime createdAt;
  final String store;
  final String tier;
  final double amount;

  Map<String, dynamic> toJson() => {
    'id': id,
    'created_at': createdAt.toIso8601String(),
    'store': store,
    'tier': tier,
    'amount': amount,
  };
}

class GroceryBudgetStatus {
  const GroceryBudgetStatus({
    required this.mode,
    required this.limit,
    required this.spent,
    required this.purchases,
  });

  final String mode;
  final double limit;
  final double spent;
  final List<GroceryPurchase> purchases;

  bool get isUnlimited => mode == 'Libre';
  bool get isConfigured => isUnlimited || limit > 0;
  double get remaining => limit - spent;
  bool get isExceeded => !isUnlimited && isConfigured && remaining < 0;
  double get progress {
    if (isUnlimited || limit <= 0) return 0;
    return (spent / limit).clamp(0, 1);
  }
}

class GroceryBudgetService {
  static const storageKey = 'grocery_purchases_v1';

  Future<List<GroceryPurchase>> purchases() async {
    final preferences = await SharedPreferences.getInstance();
    final encoded = preferences.getString(storageKey);
    if (encoded == null) return [];
    try {
      return (jsonDecode(encoded) as List<dynamic>)
          .map((item) => GroceryPurchase.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<GroceryBudgetStatus> status(
    FoodProfile profile, {
    DateTime? now,
  }) async {
    final date = now ?? DateTime.now();
    final current =
        (await purchases())
            .where(
              (purchase) =>
                  purchase.createdAt.year == date.year &&
                  purchase.createdAt.month == date.month,
            )
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return GroceryBudgetStatus(
      mode: profile.budget,
      limit: profile.monthlyBudgetArs,
      spent: current.fold(0, (sum, purchase) => sum + purchase.amount),
      purchases: current,
    );
  }

  Future<GroceryPurchase> recordPurchase({
    required String store,
    required String tier,
    required double amount,
    DateTime? createdAt,
  }) async {
    final date = createdAt ?? DateTime.now();
    final purchase = GroceryPurchase(
      id: date.microsecondsSinceEpoch.toString(),
      createdAt: date,
      store: store,
      tier: tier,
      amount: amount,
    );
    final all = await purchases();
    all.add(purchase);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      storageKey,
      jsonEncode(all.map((item) => item.toJson()).toList()),
    );
    return purchase;
  }
}
