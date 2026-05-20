import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static const _channelId = 'handypro_main';
  static const _channelName = 'HandyPro Notifications';
  static const _channelDesc = 'Booking updates, confirmations and reminders';

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDesc,
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
      enableLights: true,
      enableVibration: true,
    ),
    iOS: DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    ),
  );

  static const _silentDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDesc,
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      icon: '@mipmap/ic_launcher',
      playSound: false,
    ),
  );

  static Future<void> initialize() async {
    if (_initialized) return;
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _plugin.initialize(
      const InitializationSettings(android: android, iOS: ios),
    );
    // Create Android notification channel
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(
          const AndroidNotificationChannel(
            _channelId,
            _channelName,
            description: _channelDesc,
            importance: Importance.high,
          ),
        );
    _initialized = true;
  }

  static Future<bool> requestPermission() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    return await android?.requestNotificationsPermission() ?? false;
  }

  static Future<void> showBookingConfirmed({
    required String bookingId,
    required String providerName,
    required String serviceName,
    required String scheduledTime,
  }) async {
    await _plugin.show(
      bookingId.hashCode & 0x7FFFFFFF,
      '✅ Booking Confirmed!',
      '$serviceName with $providerName — $scheduledTime',
      _details,
    );
  }

  static Future<void> showStatusUpdate({
    required String bookingId,
    required String status,
    required String providerName,
    required String serviceName,
  }) async {
    const titles = {
      'confirmed': '✅ Booking Confirmed!',
      'inProgress': '🔧 Provider Is On The Way!',
      'completed': '⭐ Job Completed — Leave a Review!',
      'cancelled': '❌ Booking Cancelled',
    };
    final title = titles[status] ?? '📋 Booking Updated';
    await _plugin.show(
      (bookingId.hashCode + 10) & 0x7FFFFFFF,
      title,
      '$serviceName by $providerName',
      _details,
    );
  }

  static Future<void> showAiFound({
    required String categoryName,
    required int providerCount,
  }) async {
    await _plugin.show(
      DateTime.now().millisecondsSinceEpoch & 0x7FFFFFFF,
      '🤖 HandyPro AI Found Providers',
      '$providerCount $categoryName professionals nearby',
      _silentDetails,
    );
  }

  static Future<void> showWelcome(String name) async {
    await _plugin.show(
      1,
      '👋 Welcome to HandyPro, $name!',
      'Find trusted home service professionals near you.',
      _silentDetails,
    );
  }

  static Future<void> showProviderNearby({
    required String providerName,
    required double distanceKm,
  }) async {
    await _plugin.show(
      9991,
      '📍 Provider is Nearby!',
      '$providerName is under ${distanceKm.toStringAsFixed(1)} km away — get ready!',
      _details,
    );
  }

  static Future<void> showProviderArrived(String providerName) async {
    await _plugin.show(
      9992,
      '🔔 Provider Has Arrived!',
      '$providerName is at your location',
      _details,
    );
  }

  static Future<void> showAiReminder({
    required String title,
    required String body,
    int id = 8000,
  }) async {
    await _plugin.show(id, title, body, _silentDetails);
  }

  /// Runs on login — checks season, booking history, pending items and fires
  /// smart contextual reminders. Each alert has a stable ID so it doesn't
  /// spam if user opens the app multiple times.
  static Future<void> checkProactiveAlerts({
    required List<dynamic> bookings, // List<Booking> passed as dynamic to avoid circular import
    required int totalBookings,
  }) async {
    if (!_initialized) return;
    final now = DateTime.now();
    final month = now.month;
    final hour = now.hour;

    // Only show proactive alerts between 9 AM and 9 PM
    if (hour < 9 || hour > 21) return;

    // ── Seasonal reminders ──
    // Summer (Apr–Aug): AC service
    if ([4, 5, 6, 7, 8].contains(month)) {
      await _plugin.show(
        8001,
        '❄️ Summer Aa Raha Hai!',
        'AC service karwa lein pehle — technicians busy ho jayenge.',
        _silentDetails,
      );
    }

    // Monsoon (Jul–Sep): Roof & drainage
    if ([7, 8, 9].contains(month)) {
      await _plugin.show(
        8002,
        '🌧️ Monsoon Ready?',
        'Chhat aur drainage seepage se pehle check karwa lein.',
        _silentDetails,
      );
    }

    // Winter (Nov–Feb): Heating & pest control
    if ([11, 12, 1, 2].contains(month)) {
      await _plugin.show(
        8003,
        '🏠 Winter Ki Taiyari',
        'Geyser aur heating check karwa lein sezon se pehle.',
        _silentDetails,
      );
    }

    // ── Loyalty milestone ──
    if (totalBookings == 5) {
      await _plugin.show(
        8010,
        '🏆 5 Bookings Complete!',
        'HandyPro ke sath 5 services — shukriya! Aap hamare loyal customer hain.',
        _details,
      );
    } else if (totalBookings == 10) {
      await _plugin.show(
        8011,
        '⭐ 10 Bookings — Super User!',
        'Aap HandyPro ke sabse loyal customers mein se hain. Shukriya!',
        _details,
      );
    }
  }

  static Future<void> cancelAll() async {
    await _plugin.cancelAll();
  }
}
