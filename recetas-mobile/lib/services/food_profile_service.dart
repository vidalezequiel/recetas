import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/food_profile.dart';

class FoodProfileService {
  static const storageKey = 'food_profile_v1';

  Future<FoodProfile> load() async {
    final preferences = await SharedPreferences.getInstance();
    final encoded = preferences.getString(storageKey);
    if (encoded == null) return FoodProfile.empty();
    try {
      return FoodProfile.fromJson(jsonDecode(encoded) as Map<String, dynamic>);
    } catch (_) {
      return FoodProfile.empty();
    }
  }

  Future<void> save(FoodProfile profile) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(storageKey, jsonEncode(profile.toJson()));
  }
}
