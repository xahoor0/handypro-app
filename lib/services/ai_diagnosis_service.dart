import 'dart:convert';
import 'dart:io';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class AiDiagnosisService {
  static const _storageKey = 'gemini_api_key';
  static const _groqStorageKey = 'groq_api_key';
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static String _apiKey = '';
  static bool get hasApiKey => hasGroqKey;
  static String get apiKey => _apiKey;

  // Groq key (loaded from secure storage at runtime — enter via key icon in app)
  static String _groqKey = '';
  static bool get hasGroqKey => _groqKey.isNotEmpty;
  static String get groqKey => _groqKey;

  static Future<void> loadKey() async {
    // Load saved Groq key (overrides hardcoded if user updated it)
    try {
      final saved = await _storage.read(key: _groqStorageKey);
      if (saved != null && saved.isNotEmpty) _groqKey = saved;
    } catch (_) {}
  }

  static Future<void> setApiKey(String key) async {
    _apiKey = key.trim();
    try {
      if (_apiKey.isEmpty) {
        await _storage.delete(key: _storageKey);
      } else {
        await _storage.write(key: _storageKey, value: _apiKey);
      }
    } catch (_) {}
  }

  static Future<void> setGroqKey(String key) async {
    _groqKey = key.trim();
    try {
      if (_groqKey.isEmpty) {
        await _storage.delete(key: _groqStorageKey);
      } else {
        await _storage.write(key: _groqStorageKey, value: _groqKey);
      }
    } catch (_) {}
  }

  static const _systemPrompt = '''
You are a professional home maintenance diagnostic AI. Analyze the image and identify any home or appliance problems visible.

Return ONLY a valid JSON object with exactly these fields and no other text:
{
  "issue": "Specific problem name (e.g. Burst Water Pipe, AC Compressor Failure, Electrical Short Circuit)",
  "severity": "Low",
  "description": "Two-sentence description of what you see and the likely root cause.",
  "estimatedCost": "PKR X,XXX – XX,XXX",
  "urgency": "Fix within X hours/days",
  "categoryId": "plumbing",
  "categoryName": "Plumbing",
  "tips": ["Immediate tip 1", "Immediate tip 2", "Immediate tip 3"]
}

severity must be exactly one of: Low, Moderate, High, Critical
categoryId must be exactly one of: plumbing, electrical, ac_repair, carpentry, painting, cleaning, pest_control, appliance_repair, gardening, security, roofing, flooring

If the image does not clearly show a home problem, provide your best assessment of what kind of home service might be needed based on what you see. Always return valid JSON only.''';

  // Uses Groq vision (same key as chatbot — no separate key needed)
  static Future<Map<String, dynamic>> analyze(String imagePath) async {
    final imageFile = File(imagePath);
    final imageBytes = await imageFile.readAsBytes();
    final base64Image = base64Encode(imageBytes);

    final ext = imagePath.split('.').last.toLowerCase();
    final mimeType = switch (ext) {
      'png' => 'image/png',
      'gif' => 'image/gif',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };

    final response = await http
        .post(
          Uri.parse('https://api.groq.com/openai/v1/chat/completions'),
          headers: {
            'content-type': 'application/json',
            'authorization': 'Bearer $_groqKey',
          },
          body: jsonEncode({
            'model': 'meta-llama/llama-4-scout-17b-16e-instruct',
            'messages': [
              {
                'role': 'user',
                'content': [
                  {
                    'type': 'image_url',
                    'image_url': {
                      'url': 'data:$mimeType;base64,$base64Image',
                    },
                  },
                  {
                    'type': 'text',
                    'text':
                        '$_systemPrompt\n\nPlease diagnose the home maintenance issue visible in this image. Return JSON only.',
                  },
                ],
              }
            ],
            'max_tokens': 1024,
            'temperature': 0.2,
          }),
        )
        .timeout(const Duration(seconds: 45));

    if (response.statusCode != 200) {
      String errorMsg = 'API error ${response.statusCode}';
      try {
        final errorBody = jsonDecode(response.body) as Map<String, dynamic>;
        final msg = errorBody['error']?['message'] as String?;
        if (msg != null) errorMsg = msg;
      } catch (_) {}
      if (response.statusCode == 401 || response.statusCode == 403) {
        throw Exception(
            'Groq API key invalid or expired. Get a free key at console.groq.com');
      }
      if (response.statusCode == 429) {
        throw Exception('Groq quota exceeded. Please wait a minute and try again.');
      }
      throw Exception(errorMsg);
    }

    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final choices = body['choices'] as List?;
    if (choices == null || choices.isEmpty) {
      throw Exception('AI returned no response. Try again.');
    }

    final text = choices.first['message']['content'] as String;

    final jsonMatch = RegExp(r'\{[\s\S]*\}').firstMatch(text);
    if (jsonMatch == null) {
      throw Exception('Could not parse AI response. Try again.');
    }

    return jsonDecode(jsonMatch.group(0)!) as Map<String, dynamic>;
  }
}
