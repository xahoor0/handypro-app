import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/supabase_config.dart';
import '../models/models.dart';

class SupabaseService {
  static SupabaseClient get _db => Supabase.instance.client;

  static bool get isConfigured => SupabaseConfig.isConfigured;

  static Future<void> initialize() async {
    if (!isConfigured) return;
    await Supabase.initialize(
      url: SupabaseConfig.url,
      anonKey: SupabaseConfig.anonKey,
    );
  }

  // ─── Auth ──────────────────────────────────────────────────────────────────

  static User? get currentUser {
    if (!isConfigured) return null;
    try {
      return _db.auth.currentUser;
    } catch (_) {
      return null;
    }
  }
  static bool get isLoggedIn => currentUser != null;

  static Future<({String? error, String? name, String? role})> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final resp = await _db.auth.signInWithPassword(
        email: email,
        password: password,
      );
      if (resp.user == null) return (error: 'Login failed', name: null, role: null);
      final profile = await _db
          .from('profiles')
          .select()
          .eq('id', resp.user!.id)
          .maybeSingle();
      return (
        error: null,
        name: profile?['name'] as String? ?? email.split('@').first,
        role: profile?['role'] as String? ?? 'buyer',
      );
    } on AuthException catch (e) {
      return (error: e.message, name: null, role: null);
    } catch (e) {
      return (error: e.toString(), name: null, role: null);
    }
  }

  static Future<({String? error, String? name, String? role})> signUp({
    required String email,
    required String password,
    required String name,
    required String role,
    String? phone,
  }) async {
    try {
      final resp = await _db.auth.signUp(
        email: email,
        password: password,
        data: {'name': name, 'role': role},
      );
      if (resp.user == null) return (error: 'Registration failed', name: null, role: null);

      // Manually create profile in case trigger didn't fire
      try {
        await _db.from('profiles').upsert({
          'id': resp.user!.id,
          'name': name,
          'role': role,
          'phone': phone ?? '',
        });
      } catch (_) {}

      return (error: null, name: name, role: role);
    } on AuthException catch (e) {
      return (error: e.message, name: null, role: null);
    } catch (e) {
      return (error: e.toString(), name: null, role: null);
    }
  }

  static Future<void> signOut() async {
    if (!isConfigured) return;
    await _db.auth.signOut();
  }

  static Future<void> resetPassword(String email) async {
    if (!isConfigured) return;
    await _db.auth.resetPasswordForEmail(
      email,
      redirectTo: 'handypro://reset-password',
    );
  }

  static Future<String?> updatePassword(String newPassword) async {
    if (!isConfigured || currentUser == null) return 'Not authenticated';
    try {
      await _db.auth.updateUser(UserAttributes(password: newPassword));
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (e) {
      return e.toString();
    }
  }

  static Stream<void> get passwordRecoveryStream {
    if (!isConfigured) return const Stream.empty();
    return _db.auth.onAuthStateChange
        .where((data) => data.event == AuthChangeEvent.passwordRecovery)
        .map((_) {});
  }

  static Future<Map<String, dynamic>?> getProfile() async {
    if (!isConfigured || currentUser == null) return null;
    return await _db
        .from('profiles')
        .select()
        .eq('id', currentUser!.id)
        .maybeSingle();
  }

  // ─── Bookings ──────────────────────────────────────────────────────────────

  static Future<String?> saveBooking(Booking booking) async {
    if (!isConfigured || currentUser == null) return 'Not connected';
    try {
      await _db.from('bookings').insert({
        'id': booking.id,
        'user_id': currentUser!.id,
        'provider_id': booking.providerId,
        'provider_name': booking.providerName,
        'provider_initials': booking.providerInitials,
        'category_name': booking.categoryName,
        'service_name': booking.serviceName,
        'scheduled_date': booking.scheduledDate.toIso8601String(),
        'address': booking.address,
        'description': booking.description,
        'status': booking.status.name,
        'total_amount': booking.totalAmount,
        'currency': booking.currency,
      });
      return null; // success
    } catch (e) {
      return e.toString();
    }
  }

  static Future<List<Booking>> getBookings() async {
    if (!isConfigured || currentUser == null) return [];
    try {
      final rows = await _db
          .from('bookings')
          .select()
          .eq('user_id', currentUser!.id)
          .order('created_at', ascending: false);
      return rows.map<Booking>(_rowToBooking).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> updateBookingStatus(String id, BookingStatus status) async {
    if (!isConfigured || currentUser == null) return;
    await _db
        .from('bookings')
        .update({'status': status.name})
        .eq('id', id)
        .eq('user_id', currentUser!.id);
  }

  static Future<void> updateProfile(Map<String, dynamic> data) async {
    if (!isConfigured || currentUser == null) return;
    await _db.from('profiles').update(data).eq('id', currentUser!.id);
  }

  // ─── Messages ──────────────────────────────────────────────────────────────

  static Future<void> sendMessage({
    required String bookingId,
    required String message,
    required String senderName,
  }) async {
    if (!isConfigured || currentUser == null) return;
    await _db.from('messages').insert({
      'booking_id': bookingId,
      'sender_id': currentUser!.id,
      'sender_name': senderName,
      'message': message,
    });
  }

  static Future<List<Map<String, dynamic>>> getMessages(String bookingId) async {
    if (!isConfigured || currentUser == null) return [];
    try {
      return List<Map<String, dynamic>>.from(
        await _db
            .from('messages')
            .select()
            .eq('booking_id', bookingId)
            .order('created_at', ascending: true),
      );
    } catch (_) {
      return [];
    }
  }

  static RealtimeChannel? subscribeToMessages(
    String bookingId,
    void Function(Map<String, dynamic> msg) onNew,
  ) {
    if (!isConfigured || currentUser == null) return null;
    return _db
        .channel('messages_$bookingId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'booking_id',
            value: bookingId,
          ),
          callback: (payload) => onNew(payload.newRecord),
        )
        .subscribe();
  }

  // ─── Location Sharing ──────────────────────────────────────────────────────

  static Future<void> publishBuyerLocation({
    required String bookingId,
    required double lat,
    required double lng,
  }) async {
    if (!isConfigured || currentUser == null) return;
    try {
      await _db.from('buyer_locations').upsert({
        'booking_id': bookingId,
        'user_id': currentUser!.id,
        'lat': lat,
        'lng': lng,
        'updated_at': DateTime.now().toIso8601String(),
      });
    } catch (_) {}
  }

  static Future<void> publishProviderLocation({
    required String bookingId,
    required String providerId,
    required double lat,
    required double lng,
  }) async {
    if (!isConfigured) return;
    try {
      await _db.from('provider_locations').upsert({
        'booking_id': bookingId,
        'provider_id': providerId,
        'lat': lat,
        'lng': lng,
        'updated_at': DateTime.now().toIso8601String(),
      });
    } catch (_) {}
  }

  static RealtimeChannel? subscribeToProviderLocation(
    String bookingId,
    void Function(double lat, double lng) onUpdate,
  ) {
    if (!isConfigured) return null;
    return _db
        .channel('prov_loc_$bookingId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'provider_locations',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'booking_id',
            value: bookingId,
          ),
          callback: (payload) {
            final row = payload.newRecord;
            final lat = (row['lat'] as num?)?.toDouble();
            final lng = (row['lng'] as num?)?.toDouble();
            if (lat != null && lng != null) onUpdate(lat, lng);
          },
        )
        .subscribe();
  }

  static RealtimeChannel? subscribeToBuyerLocation(
    String bookingId,
    void Function(double lat, double lng) onUpdate,
  ) {
    if (!isConfigured) return null;
    return _db
        .channel('buyer_loc_$bookingId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'buyer_locations',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'booking_id',
            value: bookingId,
          ),
          callback: (payload) {
            final row = payload.newRecord;
            final lat = (row['lat'] as num?)?.toDouble();
            final lng = (row['lng'] as num?)?.toDouble();
            if (lat != null && lng != null) onUpdate(lat, lng);
          },
        )
        .subscribe();
  }

  // ─── Realtime subscription ─────────────────────────────────────────────────

  static RealtimeChannel? subscribeToBookings(
    void Function(Booking updated) onUpdate,
  ) {
    if (!isConfigured || currentUser == null) return null;
    return _db
        .channel('bookings_${currentUser!.id}')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'bookings',
          callback: (payload) {
            try {
              onUpdate(_rowToBooking(payload.newRecord));
            } catch (_) {}
          },
        )
        .subscribe();
  }

  // ─── Service Providers ────────────────────────────────────────────────────

  static Future<List<ServiceProvider>> getProviders() async {
    if (!isConfigured) return [];
    try {
      final rows = await _db
          .from('service_providers')
          .select('*, service_packages(*), provider_reviews(*)')
          .order('rating', ascending: false);
      return rows.map<ServiceProvider>(_rowToProvider).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> seedProviders(List<ServiceProvider> providers) async {
    if (!isConfigured || currentUser == null) return;
    try {
      await _db.from('service_providers').upsert(
        providers.map((p) => {
          'id': p.id,
          'name': p.name,
          'initials': p.initials,
          'avatar_color': _colorToHex(p.avatarColor),
          'rating': p.rating,
          'review_count': p.reviewCount,
          'category_id': p.categoryId,
          'category_name': p.categoryName,
          'city': p.city,
          'country': p.country,
          'country_code': p.countryCode,
          'lat': p.lat,
          'lng': p.lng,
          'hourly_rate': p.hourlyRate,
          'currency': p.currency,
          'bio': p.bio,
          'is_verified': p.isVerified,
          'is_online': p.isOnline,
          'jobs_completed': p.jobsCompleted,
          'response_time': p.responseTime,
          'skills': p.skills,
          'cancellation_rate': p.cancellationRate,
          'on_time_score': p.onTimeScore,
          'experience_years': p.experienceYears,
          'specialization': p.specialization,
        }).toList(),
      );

      final pkgRows = <Map<String, dynamic>>[];
      for (final p in providers) {
        for (int i = 0; i < p.packages.length; i++) {
          final pkg = p.packages[i];
          pkgRows.add({
            'id': '${p.id}_pkg_$i',
            'provider_id': p.id,
            'sort_order': i,
            'name': pkg.name,
            'description': pkg.description,
            'price': pkg.price,
            'delivery_days': pkg.deliveryDays,
            'features': pkg.features,
          });
        }
      }
      if (pkgRows.isNotEmpty) {
        await _db.from('service_packages').upsert(pkgRows);
      }

      final revRows = <Map<String, dynamic>>[];
      for (final p in providers) {
        for (final r in p.reviews) {
          revRows.add({
            'id': r.id,
            'provider_id': p.id,
            'buyer_name': r.buyerName,
            'buyer_initials': r.buyerInitials,
            'buyer_avatar_color': _colorToHex(r.buyerAvatarColor),
            'rating': r.rating,
            'comment': r.comment,
            'date': r.date.toIso8601String(),
          });
        }
      }
      if (revRows.isNotEmpty) {
        await _db.from('provider_reviews').upsert(revRows);
      }
    } catch (_) {}
  }

  // ─── Helper ────────────────────────────────────────────────────────────────

  static String _colorToHex(Color c) {
    final argb = c.toARGB32();
    final r = ((argb >> 16) & 0xFF).toRadixString(16).padLeft(2, '0');
    final g = ((argb >> 8) & 0xFF).toRadixString(16).padLeft(2, '0');
    final b = (argb & 0xFF).toRadixString(16).padLeft(2, '0');
    return '#$r$g$b';
  }

  static Color _hexToColor(String hex) {
    final h = hex.replaceFirst('#', '');
    return Color(int.parse('FF${h.padLeft(6, '0')}', radix: 16));
  }

  static ServiceProvider _rowToProvider(Map<String, dynamic> row) {
    final pkgRows = List<Map<String, dynamic>>.from(
        (row['service_packages'] as List? ?? []));
    pkgRows.sort((a, b) =>
        ((a['sort_order'] as int?) ?? 0).compareTo((b['sort_order'] as int?) ?? 0));
    final packages = pkgRows.isEmpty
        ? [
            ServicePackage(
              name: 'Standard',
              description: 'Standard service',
              price: (row['hourly_rate'] as num?)?.toDouble() ?? 0,
              deliveryDays: 1,
              features: const [],
            )
          ]
        : pkgRows
            .map<ServicePackage>((pkg) => ServicePackage(
                  name: pkg['name'] as String? ?? 'Package',
                  description: pkg['description'] as String? ?? '',
                  price: (pkg['price'] as num?)?.toDouble() ?? 0,
                  deliveryDays: (pkg['delivery_days'] as int?) ?? 1,
                  features: List<String>.from(pkg['features'] as List? ?? []),
                ))
            .toList();

    final revRows = List<Map<String, dynamic>>.from(
        (row['provider_reviews'] as List? ?? []));
    final reviews = revRows
        .map<Review>((r) => Review(
              id: r['id'] as String? ?? '',
              buyerName: r['buyer_name'] as String? ?? '',
              buyerInitials: r['buyer_initials'] as String? ?? '',
              buyerAvatarColor:
                  _hexToColor(r['buyer_avatar_color'] as String? ?? '#3B82F6'),
              rating: (r['rating'] as num?)?.toDouble() ?? 5.0,
              comment: r['comment'] as String? ?? '',
              date: DateTime.tryParse(r['date'] as String? ?? '') ??
                  DateTime.now(),
            ))
        .toList();

    return ServiceProvider(
      id: row['id'] as String,
      name: row['name'] as String,
      initials: row['initials'] as String? ?? '',
      avatarColor: _hexToColor(row['avatar_color'] as String? ?? '#3B82F6'),
      rating: (row['rating'] as num?)?.toDouble() ?? 0,
      reviewCount: (row['review_count'] as int?) ?? 0,
      categoryId: row['category_id'] as String? ?? '',
      categoryName: row['category_name'] as String? ?? '',
      city: row['city'] as String? ?? '',
      country: row['country'] as String? ?? 'Pakistan',
      countryCode: row['country_code'] as String? ?? 'PK',
      lat: (row['lat'] as num?)?.toDouble() ?? 0,
      lng: (row['lng'] as num?)?.toDouble() ?? 0,
      hourlyRate: (row['hourly_rate'] as num?)?.toDouble() ?? 0,
      currency: row['currency'] as String? ?? 'PKR',
      bio: row['bio'] as String? ?? '',
      isVerified: row['is_verified'] as bool? ?? false,
      isOnline: row['is_online'] as bool? ?? false,
      jobsCompleted: (row['jobs_completed'] as int?) ?? 0,
      responseTime: row['response_time'] as String? ?? '< 2 hours',
      skills: List<String>.from(row['skills'] as List? ?? []),
      packages: packages,
      reviews: reviews,
      cancellationRate: (row['cancellation_rate'] as num?)?.toDouble() ?? 0.05,
      onTimeScore: (row['on_time_score'] as num?)?.toDouble() ?? 90.0,
      experienceYears: (row['experience_years'] as int?) ?? 3,
      specialization: row['specialization'] as String? ?? 'intermediate',
    );
  }

  static Booking _rowToBooking(Map<String, dynamic> row) {
    final statusStr = row['status'] as String? ?? 'pending';
    final status = BookingStatus.values.firstWhere(
      (s) => s.name == statusStr,
      orElse: () => BookingStatus.pending,
    );
    return Booking(
      id: row['id'] as String,
      providerId: row['provider_id'] as String? ?? '',
      providerName: row['provider_name'] as String? ?? '',
      providerInitials: row['provider_initials'] as String? ?? '??',
      providerAvatarColor: const Color(0xFF6366F1),
      categoryName: row['category_name'] as String? ?? '',
      serviceName: row['service_name'] as String? ?? '',
      scheduledDate: DateTime.parse(row['scheduled_date'] as String),
      address: row['address'] as String? ?? '',
      description: row['description'] as String? ?? '',
      status: status,
      totalAmount: (row['total_amount'] as num?)?.toDouble() ?? 0.0,
      currency: row['currency'] as String? ?? 'PKR',
    );
  }
}
