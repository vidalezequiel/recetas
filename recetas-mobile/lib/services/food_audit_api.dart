import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/food_profile.dart';

class FoodAuditWarning {
  const FoodAuditWarning({
    required this.title,
    required this.detail,
    required this.severity,
  });

  factory FoodAuditWarning.fromJson(Map<String, dynamic> json) =>
      FoodAuditWarning(
        title: json['title'] as String? ?? 'Revisar',
        detail: json['detail'] as String? ?? '',
        severity: json['severity'] as String? ?? 'info',
      );

  final String title;
  final String detail;
  final String severity;
}

class FoodAuditResult {
  const FoodAuditResult({
    required this.level,
    required this.summary,
    required this.warnings,
    required this.suggestions,
  });

  factory FoodAuditResult.fromJson(Map<String, dynamic> json) =>
      FoodAuditResult(
        level: json['level'] as String? ?? 'review',
        summary: json['summary'] as String? ?? 'Revisión completada.',
        warnings: (json['warnings'] as List<dynamic>? ?? const [])
            .map(
              (item) => FoodAuditWarning.fromJson(item as Map<String, dynamic>),
            )
            .toList(),
        suggestions: List<String>.from(
          json['suggestions'] as List<dynamic>? ?? const [],
        ),
      );

  final String level;
  final String summary;
  final List<FoodAuditWarning> warnings;
  final List<String> suggestions;
}

class FoodAuditApi {
  static const _endpoint = 'http://10.0.2.2:8000/api/assistant/audit';

  Future<FoodAuditResult> audit({
    required String type,
    required Map<String, dynamic> subject,
    required FoodProfile profile,
  }) async {
    final response = await http
        .post(
          Uri.parse(_endpoint),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({
            'type': type,
            'subject': subject,
            'profile': profile.toJson(),
          }),
        )
        .timeout(const Duration(seconds: 45));

    if (response.statusCode != 200) {
      throw Exception('No se pudo completar la revisión.');
    }
    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    return FoodAuditResult.fromJson(payload['data'] as Map<String, dynamic>);
  }
}
