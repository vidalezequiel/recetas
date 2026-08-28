import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

class ScannedProduct {
  const ScannedProduct({
    required this.name,
    required this.amount,
    required this.location,
    required this.confidence,
    required this.notes,
    this.expirationDays,
  });

  final String name;
  final String amount;
  final String location;
  final int? expirationDays;
  final double confidence;
  final String notes;
}

class ProductScannerApi {
  static const _endpoint = 'http://10.0.2.2:8000/api/assistant/scan-product';

  Future<ScannedProduct> scan(XFile image) async {
    final bytes = await image.readAsBytes();
    final extension = image.name.toLowerCase().split('.').last;
    final mimeType = switch (extension) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };
    final response = await http
        .post(
          Uri.parse(_endpoint),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({
            'image_base64': base64Encode(bytes),
            'mime_type': mimeType,
          }),
        )
        .timeout(const Duration(seconds: 60));
    if (response.statusCode != 200) {
      throw Exception('No se pudo reconocer el producto.');
    }

    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    final data = payload['data'] as Map<String, dynamic>;
    return ScannedProduct(
      name: data['name'] as String,
      amount: data['amount'] as String? ?? '',
      location: data['location'] as String? ?? 'Alacena',
      expirationDays: (data['expiration_days'] as num?)?.toInt(),
      confidence: (data['confidence'] as num?)?.toDouble() ?? 0,
      notes: data['notes'] as String? ?? '',
    );
  }
}
