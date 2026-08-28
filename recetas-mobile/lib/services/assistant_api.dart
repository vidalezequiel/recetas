import 'dart:convert';

import 'package:http/http.dart' as http;

class AssistantMessage {
  const AssistantMessage({required this.role, required this.text});

  final String role;
  final String text;

  Map<String, String> toJson() => {'role': role, 'text': text};
}

class AssistantAction {
  const AssistantAction({required this.type, required this.value});

  final String type;
  final Object value;

  factory AssistantAction.fromJson(Map<String, dynamic> json) {
    return AssistantAction(
      type: json['type'] as String? ?? '',
      value: json['value'] ?? '',
    );
  }
}

class AssistantReply {
  const AssistantReply({
    required this.text,
    required this.actions,
    required this.model,
  });

  final String text;
  final List<AssistantAction> actions;
  final String model;
}

class AssistantApi {
  static const _endpoint = 'http://10.0.2.2:8000/api/assistant/chat';

  Future<AssistantReply> send({
    required List<AssistantMessage> messages,
    required Map<String, dynamic> context,
  }) async {
    final response = await http
        .post(
          Uri.parse(_endpoint),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({
            'messages': messages.map((message) => message.toJson()).toList(),
            'context': context,
          }),
        )
        .timeout(const Duration(seconds: 50));

    if (response.statusCode != 200) {
      throw Exception(
        'El asistente no está disponible (${response.statusCode}).',
      );
    }
    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    final data = payload['data'] as Map<String, dynamic>;
    return AssistantReply(
      text: data['reply'] as String,
      actions: (data['actions'] as List<dynamic>? ?? [])
          .map(
            (action) =>
                AssistantAction.fromJson(action as Map<String, dynamic>),
          )
          .toList(),
      model: data['model'] as String? ?? 'Asistente',
    );
  }
}
