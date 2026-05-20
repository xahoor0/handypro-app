import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:handypro/models/models.dart';
import 'package:handypro/data/mock_data.dart';
import 'package:handypro/providers/app_provider.dart';

void main() {
  group('HandyPro Core Models & Business Logic Tests', () {
    test('BookingStatus Extension returns correct labels and colors', () {
      expect(BookingStatus.pending.label, 'Pending');
      expect(BookingStatus.confirmed.label, 'Confirmed');
      expect(BookingStatus.inProgress.label, 'In Progress');
      expect(BookingStatus.completed.label, 'Completed');
      expect(BookingStatus.cancelled.label, 'Cancelled');

      expect(BookingStatus.pending.color, const Color(0xFFF59E0B));
      expect(BookingStatus.completed.color, const Color(0xFF10B981));
    });

    test('ServiceProvider distance calculation', () {
      final provider = ServiceProvider(
        id: '1',
        name: 'Test Plumber',
        initials: 'TP',
        avatarColor: Colors.blue,
        rating: 4.8,
        reviewCount: 12,
        categoryId: 'plumbing',
        categoryName: 'Plumbing',
        city: 'Karachi',
        country: 'Pakistan',
        countryCode: 'PK',
        lat: 24.8607,
        lng: 67.0011,
        hourlyRate: 1500,
        currency: 'PKR',
        bio: 'Professional plumber',
        isVerified: true,
        isOnline: true,
        jobsCompleted: 150,
        responseTime: '10 mins',
        skills: ['Leak repair'],
        packages: [],
        reviews: [],
      );

      // Distance to the same coordinates should be 0
      expect(provider.distanceTo(24.8607, 67.0011), closeTo(0.0, 0.1));

      // Distance to Lahore (~1000km away) should be large
      final distToLahore = provider.distanceTo(31.5204, 74.3587);
      expect(distToLahore, greaterThan(800.0));
      expect(distToLahore, lessThan(1200.0));
    });

    test('ServiceProvider matchScore calculations based on criteria', () {
      final provider = ServiceProvider(
        id: '1',
        name: 'Plumber',
        initials: 'P',
        avatarColor: Colors.blue,
        rating: 4.5,
        reviewCount: 10,
        categoryId: 'plumbing',
        categoryName: 'Plumbing',
        city: 'Karachi',
        country: 'Pakistan',
        countryCode: 'PK',
        lat: 24.8607,
        lng: 67.0011,
        hourlyRate: 1500,
        currency: 'PKR',
        bio: 'Bio',
        isVerified: true,
        isOnline: true,
        jobsCompleted: 10,
        responseTime: '10m',
        skills: [],
        packages: [],
        reviews: [],
        cancellationRate: 0.0,
        onTimeScore: 100.0,
        specialization: 'intermediate',
      );

      final score = provider.matchScore(
        userLat: 24.8607,
        userLng: 67.0011,
        complexity: 'intermediate',
        urgency: 'normal',
      );

      expect(score, isA<double>());
      expect(score, greaterThan(0.0));
    });

    test('MockData filterProviders returns filtered items', () {
      final plumbingProviders = MockData.filterProviders(categoryId: 'plumbing');
      for (final p in plumbingProviders) {
        expect(p.categoryId, 'plumbing');
      }
    });

    test('AppProvider location management and labels', () {
      final provider = AppProvider();
      expect(provider.locationLabel, 'Set Location');
      expect(provider.hasLocation, false);

      const country = CountryModel(
        name: 'Pakistan',
        code: 'PK',
        flag: '🇵🇰',
        currency: 'PKR',
        cities: [],
      );
      const city = CityModel(name: 'Karachi', lat: 24.8607, lng: 67.0011);

      provider.setLocation(country, city);
      expect(provider.locationLabel, 'Karachi, Pakistan');
      expect(provider.hasLocation, true);
    });

    test('AppProvider budget filter works correctly', () {
      final provider = AppProvider();
      provider.setBudgetRange(1000, 3000);
      expect(provider.minBudget, 1000.0);
      expect(provider.maxBudget, 3000.0);

      provider.resetFilters();
      expect(provider.minBudget, 0.0);
      expect(provider.maxBudget, 50000.0);
    });

    test('AppProvider favorites addition and retrieval', () {
      final appProvider = AppProvider();
      final plumber = MockData.providers.first;

      expect(appProvider.isFavorite(plumber.id), false);
      appProvider.toggleFavorite(plumber);
      expect(appProvider.isFavorite(plumber.id), true);
      appProvider.toggleFavorite(plumber);
      expect(appProvider.isFavorite(plumber.id), false);
    });

    test('AppProvider booking adding and retrieval', () async {
      final appProvider = AppProvider();
      final initialCount = appProvider.bookings.length;

      final booking = Booking(
        id: 'test_id',
        providerId: '1',
        providerName: 'Plumber',
        providerInitials: 'P',
        providerAvatarColor: Colors.blue,
        categoryName: 'Plumbing',
        serviceName: 'Standard',
        scheduledDate: DateTime.now(),
        address: 'Test Address',
        description: 'Test Description',
        status: BookingStatus.pending,
        totalAmount: 1500.0,
        currency: 'PKR',
      );

      await appProvider.addBooking(booking);
      expect(appProvider.bookings.length, initialCount + 1);
      expect(appProvider.bookings.first.id, 'test_id');
    });
  });
}
