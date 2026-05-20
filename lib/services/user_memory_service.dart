import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/models.dart';

/// Persistent AI memory — learns from every interaction and booking.
/// Stored securely across app restarts. Injected into every Groq call
/// so the AI behaves like it truly knows the user.
class UserMemoryService {
  static const _storage = FlutterSecureStorage();
  static const _key = 'handypro_ai_memory_v2';

  static Map<String, dynamic> _data = {
    'serviceHistory': <String>[],    // categoryIds used (most recent first)
    'providerHistory': <String>[],   // provider names booked
    'preferredSlots': <String>[],    // time slots they tend to pick
    'budgetTier': 'standard',        // basic / standard / premium
    'totalBookings': 0,
    'lastBookedCategory': null,
    'conversationCount': 0,
    'languageHint': 'mixed',         // 'urdu' / 'english' / 'mixed'
    'userName': null,
    'cityHint': null,
    'personalNotes': <String>[],     // things AI should remember
  };

  static bool _loaded = false;

  static Future<void> load() async {
    if (_loaded) return;
    try {
      final json = await _storage.read(key: _key);
      if (json != null) {
        _data = Map<String, dynamic>.from(jsonDecode(json) as Map);
      }
    } catch (_) {}
    _loaded = true;
  }

  static Future<void> save() async {
    try {
      await _storage.write(key: _key, value: jsonEncode(_data));
    } catch (_) {}
  }

  static Future<void> clear() async {
    _data = {
      'serviceHistory': <String>[],
      'providerHistory': <String>[],
      'preferredSlots': <String>[],
      'budgetTier': 'standard',
      'totalBookings': 0,
      'lastBookedCategory': null,
      'conversationCount': 0,
      'languageHint': 'mixed',
      'userName': null,
      'cityHint': null,
      'personalNotes': <String>[],
    };
    await _storage.delete(key: _key);
    _loaded = false;
  }

  static void setUserName(String name) {
    _data['userName'] = name;
    save();
  }

  static void setCity(String city) {
    _data['cityHint'] = city;
    save();
  }

  static void incrementConversation() {
    _data['conversationCount'] = (_data['conversationCount'] ?? 0) + 1;
  }

  static void addPersonalNote(String note) {
    final notes = List<String>.from(_data['personalNotes'] ?? []);
    if (!notes.contains(note)) {
      notes.insert(0, note);
      if (notes.length > 8) notes.removeLast();
      _data['personalNotes'] = notes;
      save();
    }
  }

  static void recordBooking(Booking booking) {
    final catId = booking.categoryName.toLowerCase().replaceAll(' ', '_');

    // Service history
    final history = List<String>.from(_data['serviceHistory'] ?? []);
    history.remove(catId);
    history.insert(0, catId);
    if (history.length > 12) history.removeLast();
    _data['serviceHistory'] = history;

    // Provider history
    final providers = List<String>.from(_data['providerHistory'] ?? []);
    providers.remove(booking.providerName);
    providers.insert(0, booking.providerName);
    if (providers.length > 6) providers.removeLast();
    _data['providerHistory'] = providers;

    _data['totalBookings'] = (_data['totalBookings'] ?? 0) + 1;
    _data['lastBookedCategory'] = catId;

    // Determine budget tier
    final amount = booking.totalAmount;
    if (amount < 1500) {
      _data['budgetTier'] = 'basic';
    } else if (amount < 3500) {
      _data['budgetTier'] = 'standard';
    } else {
      _data['budgetTier'] = 'premium';
    }

    save();
  }

  static void detectLanguage(String message) {
    final hasUrdu = RegExp(r'[ا-ی]').hasMatch(message) ||
        message.contains('hai') ||
        message.contains('karo') ||
        message.contains('chahiye') ||
        message.contains('mujhe') ||
        message.contains('aur') ||
        message.contains('nahi') ||
        message.contains('kya') ||
        message.contains('bhai');
    final hasEnglish = RegExp(r'[a-zA-Z]{4,}').hasMatch(message);
    if (hasUrdu && hasEnglish) {
      _data['languageHint'] = 'mixed';
    } else if (hasUrdu) {
      _data['languageHint'] = 'urdu';
    } else if (hasEnglish) {
      _data['languageHint'] = 'english';
    }
  }

  /// Builds the context string injected into every Groq API call.
  static String buildContextString() {
    final history = List<String>.from(_data['serviceHistory'] ?? []);
    final providers = List<String>.from(_data['providerHistory'] ?? []);
    final slots = List<String>.from(_data['preferredSlots'] ?? []);
    final notes = List<String>.from(_data['personalNotes'] ?? []);
    final total = (_data['totalBookings'] ?? 0) as int;
    final tier = _data['budgetTier'] ?? 'standard';
    final lang = _data['languageHint'] ?? 'mixed';
    final name = _data['userName'];
    final city = _data['cityHint'];
    final convCount = (_data['conversationCount'] ?? 0) as int;

    final sb = StringBuffer();
    sb.writeln('[USER MEMORY & PREFERENCES]');
    if (name != null) sb.writeln('User name: $name');
    if (city != null) sb.writeln('City: $city');
    sb.writeln('Language preference: $lang — match this in your replies');
    sb.writeln('Total bookings made: $total');
    sb.writeln('Total AI conversations: $convCount');

    if (total == 0) {
      sb.writeln('User type: First-time user — be extra warm, guide them gently');
    } else if (total == 1) {
      sb.writeln('User type: New user — they booked once before, acknowledge it');
    } else if (total >= 5) {
      sb.writeln('User type: Loyal customer ($total bookings) — show appreciation');
    }

    if (history.isNotEmpty) {
      sb.writeln('Services used before: ${history.take(5).join(', ')}');
      sb.writeln('Favorite service type: ${history.first}');
    }
    if (providers.isNotEmpty) {
      sb.writeln('Providers they\'ve booked: ${providers.join(', ')}');
    }
    if (slots.isNotEmpty) {
      sb.writeln('Preferred time slots: ${slots.take(3).join(', ')}');
    }
    sb.writeln('Budget preference: $tier');
    if (notes.isNotEmpty) {
      sb.writeln('Personal notes to remember: ${notes.join('; ')}');
    }
    sb.writeln('[END USER MEMORY]');

    return sb.toString();
  }

  // Getters for UI use
  static int get totalBookings => (_data['totalBookings'] ?? 0) as int;
  static String get budgetTier => _data['budgetTier'] ?? 'standard';
  static List<String> get serviceHistory =>
      List<String>.from(_data['serviceHistory'] ?? []);
  static String? get lastBookedCategory => _data['lastBookedCategory'];
}
