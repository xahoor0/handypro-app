import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/models.dart';
import '../data/mock_data.dart';
import '../services/supabase_service.dart';
import '../services/notification_service.dart';

enum UserRole { buyer, seller }

class AppProvider extends ChangeNotifier {
  UserRole _role = UserRole.buyer;
  bool _isLoggedIn = false;
  String _userName = 'Guest User';
  String _userEmail = '';
  ThemeMode _themeMode = ThemeMode.light;

  CountryModel? _selectedCountry;
  CityModel? _selectedCity;
  double _distanceRadius = 50.0;
  double _minBudget = 0;
  double _maxBudget = 50000;
  String _sortBy = 'rating';

  double? _filterLat;
  double? _filterLng;
  String _filterLocationName = 'Set Location';

  // AI chat history — persists across role switches, no notifyListeners needed
  final List<Map<String, dynamic>> _aiHistory = [];
  final List<Map<String, dynamic>> _aiChatMsgs = [];

  List<Map<String, dynamic>> get aiHistory => List.unmodifiable(_aiHistory);
  List<Map<String, dynamic>> get aiChatMsgs => List.unmodifiable(_aiChatMsgs);

  void saveAiChat(
    List<Map<String, dynamic>> history,
    List<Map<String, dynamic>> msgs,
  ) {
    _aiHistory
      ..clear()
      ..addAll(history);
    _aiChatMsgs
      ..clear()
      ..addAll(msgs.length > 40 ? msgs.sublist(msgs.length - 40) : msgs);
  }

  void clearAiChat() {
    _aiHistory.clear();
    _aiChatMsgs.clear();
  }

  final List<ServiceProvider> _favorites = [];
  List<Booking> _bookings = [];
  List<ChatConversation> _chats = [];

  RealtimeChannel? _bookingChannel;

  UserRole get role => _role;
  bool get isLoggedIn => _isLoggedIn;
  String get userName => _userName;
  String get userEmail => _userEmail;
  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;
  double? get filterLat => _filterLat;
  double? get filterLng => _filterLng;

  void toggleDarkMode() {
    _themeMode = isDarkMode ? ThemeMode.light : ThemeMode.dark;
    notifyListeners();
  }

  CountryModel? get selectedCountry => _selectedCountry;
  CityModel? get selectedCity => _selectedCity;
  double get distanceRadius => _distanceRadius;
  double get minBudget => _minBudget;
  double get maxBudget => _maxBudget;
  String get sortBy => _sortBy;

  List<ServiceProvider> get favorites => _favorites;
  List<Booking> get bookings => _bookings;
  List<ChatConversation> get chats => _chats;

  String get locationLabel {
    if (_filterLat != null) return _filterLocationName;
    if (_selectedCity != null && _selectedCountry != null) {
      return '${_selectedCity!.name}, ${_selectedCountry!.name}';
    }
    if (_selectedCountry != null) return _selectedCountry!.name;
    return 'Set Location';
  }

  bool get hasLocation => _filterLat != null || _selectedCity != null;

  void setRole(UserRole role) {
    _role = role;
    notifyListeners();
  }

  Future<void> login(String name, String email) async {
    _isLoggedIn = true;
    _userName = name;
    _userEmail = email;
    _chats = List.from(MockData.sampleChats);

    // Real bookings from Supabase — no mock fallback when configured
    if (SupabaseService.isConfigured && SupabaseService.isLoggedIn) {
      _bookings = await SupabaseService.getBookings();
      _subscribeToBookings();
    } else {
      // Demo mode only (Supabase not configured)
      _bookings = List.from(MockData.sampleBookings);
    }

    // Load real providers from Supabase (seeds on first run)
    await loadProviders();

    // Request notification permission + show welcome
    await NotificationService.requestPermission();
    await NotificationService.showWelcome(name);

    notifyListeners();
  }

  Future<void> refreshBookings() async {
    if (!SupabaseService.isConfigured || !SupabaseService.isLoggedIn) return;
    try {
      _bookings = await SupabaseService.getBookings();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> loadProviders() async {
    if (!SupabaseService.isConfigured) return;
    try {
      var list = await SupabaseService.getProviders();
      if (list.isEmpty && SupabaseService.isLoggedIn) {
        // First run: seed mock data into Supabase then fetch back
        await SupabaseService.seedProviders(MockData.providers);
        list = await SupabaseService.getProviders();
      }
      if (list.isNotEmpty) {
        MockData.setLiveProviders(list);
        notifyListeners();
      }
    } catch (_) {}
  }

  void _subscribeToBookings() {
    _bookingChannel?.unsubscribe();
    _bookingChannel = SupabaseService.subscribeToBookings((updated) {
      final idx = _bookings.indexWhere((b) => b.id == updated.id);
      if (idx != -1) {
        final old = _bookings[idx];
        _bookings[idx] = updated;
        notifyListeners();
        // Show notification if status changed
        if (old.status != updated.status) {
          NotificationService.showStatusUpdate(
            bookingId: updated.id,
            status: updated.status.name,
            providerName: updated.providerName,
            serviceName: updated.serviceName,
          );
        }
      }
    });
  }

  Future<void> logout() async {
    _bookingChannel?.unsubscribe();
    _bookingChannel = null;
    await SupabaseService.signOut();
    _isLoggedIn = false;
    _userName = 'Guest User';
    _userEmail = '';
    _bookings = [];
    _favorites.clear();
    _filterLat = null;
    _filterLng = null;
    _filterLocationName = 'Set Location';
    clearAiChat();
    notifyListeners();
  }

  void setLocation(CountryModel country, CityModel city) {
    _selectedCountry = country;
    _selectedCity = city;
    notifyListeners();
  }

  void setMapLocation({
    required double lat,
    required double lng,
    required double radiusKm,
    required String label,
  }) {
    _filterLat = lat;
    _filterLng = lng;
    _distanceRadius = radiusKm;
    _filterLocationName = label;
    _selectedCity = null;
    _selectedCountry = null;
    notifyListeners();
  }

  void setDistanceRadius(double km) {
    _distanceRadius = km;
    notifyListeners();
  }

  void setBudgetRange(double min, double max) {
    _minBudget = min;
    _maxBudget = max;
    notifyListeners();
  }

  void setSortBy(String sort) {
    _sortBy = sort;
    notifyListeners();
  }

  void resetFilters() {
    _distanceRadius = 50.0;
    _minBudget = 0;
    _maxBudget = 50000;
    _sortBy = 'rating';
    notifyListeners();
  }

  void toggleFavorite(ServiceProvider provider) {
    final exists = _favorites.any((f) => f.id == provider.id);
    if (exists) {
      _favorites.removeWhere((f) => f.id == provider.id);
      provider.isFavorite = false;
    } else {
      _favorites.add(provider);
      provider.isFavorite = true;
    }
    notifyListeners();
  }

  bool isFavorite(String providerId) {
    return _favorites.any((f) => f.id == providerId);
  }

  Future<void> updateUserName(String name) async {
    _userName = name;
    if (SupabaseService.isConfigured && SupabaseService.isLoggedIn) {
      try { await SupabaseService.updateProfile({'name': name}); } catch (_) {}
    }
    notifyListeners();
  }

  void markBookingReviewed(String id) {
    final idx = _bookings.indexWhere((b) => b.id == id);
    if (idx != -1) {
      _bookings[idx].isReviewed = true;
      notifyListeners();
    }
  }

  void updateBookingStatus(String id, BookingStatus status) {
    final idx = _bookings.indexWhere((b) => b.id == id);
    if (idx != -1) {
      _bookings[idx].status = status;
      notifyListeners();
      if (SupabaseService.isConfigured && SupabaseService.isLoggedIn) {
        SupabaseService.updateBookingStatus(id, status);
      }
    }
  }

  Future<void> addBooking(Booking booking) async {
    _bookings.insert(0, booking);
    notifyListeners();

    // Save to Supabase in background
    if (SupabaseService.isConfigured && SupabaseService.isLoggedIn) {
      SupabaseService.saveBooking(booking);
    }

    // Fire-and-forget notification — never block booking flow
    NotificationService.showBookingConfirmed(
      bookingId: booking.id,
      providerName: booking.providerName,
      serviceName: booking.serviceName,
      scheduledTime: _formatDate(booking.scheduledDate),
    ).catchError((_) {});
  }

  String _formatDate(DateTime dt) {
    final months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    return '${dt.day} ${months[dt.month - 1]}, ${dt.hour.toString().padLeft(2,'0')}:${dt.minute.toString().padLeft(2,'0')}';
  }

  List<ServiceProvider> getFilteredProviders({String? categoryId}) {
    return MockData.filterProviders(
      categoryId: categoryId,
      city: _selectedCity?.name,
      userLat: _filterLat ?? _selectedCity?.lat,
      userLng: _filterLng ?? _selectedCity?.lng,
      maxDistanceKm: hasLocation ? _distanceRadius : null,
      minBudget: _minBudget > 0 ? _minBudget : null,
      maxBudget: _maxBudget < 50000 ? _maxBudget : null,
      sortBy: _sortBy,
    );
  }

  @override
  void dispose() {
    _bookingChannel?.unsubscribe();
    super.dispose();
  }
}
