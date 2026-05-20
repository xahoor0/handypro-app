import 'dart:math';
import 'package:flutter/material.dart';

class CategoryModel {
  final String id;
  final String name;
  final IconData icon;
  final Color color;
  final String description;
  final int providerCount;

  const CategoryModel({
    required this.id,
    required this.name,
    required this.icon,
    required this.color,
    required this.description,
    required this.providerCount,
  });
}

class ServicePackage {
  final String name;
  final String description;
  final double price;
  final int deliveryDays;
  final List<String> features;

  const ServicePackage({
    required this.name,
    required this.description,
    required this.price,
    required this.deliveryDays,
    required this.features,
  });
}

class Review {
  final String id;
  final String buyerName;
  final String buyerInitials;
  final Color buyerAvatarColor;
  final double rating;
  final String comment;
  final DateTime date;

  const Review({
    required this.id,
    required this.buyerName,
    required this.buyerInitials,
    required this.buyerAvatarColor,
    required this.rating,
    required this.comment,
    required this.date,
  });
}

class ServiceProvider {
  final String id;
  final String name;
  final String initials;
  final Color avatarColor;
  final double rating;
  final int reviewCount;
  final String categoryId;
  final String categoryName;
  final String city;
  final String country;
  final String countryCode;
  final double lat;
  final double lng;
  final double hourlyRate;
  final String currency;
  final String bio;
  final bool isVerified;
  final bool isOnline;
  final int jobsCompleted;
  final String responseTime;
  final List<String> skills;
  final List<ServicePackage> packages;
  final List<Review> reviews;
  bool isFavorite;
  // Advanced matching factors
  final double cancellationRate;   // 0.0–1.0 (lower is better)
  final double onTimeScore;        // 0–100 (higher is better)
  final int experienceYears;
  final String specialization;     // basic | intermediate | advanced | expert
  final List<String> availableSlots;
  final int currentJobs;           // active jobs (capacity check)
  final int maxCapacity;           // max parallel jobs

  ServiceProvider({
    required this.id,
    required this.name,
    required this.initials,
    required this.avatarColor,
    required this.rating,
    required this.reviewCount,
    required this.categoryId,
    required this.categoryName,
    required this.city,
    required this.country,
    required this.countryCode,
    required this.lat,
    required this.lng,
    required this.hourlyRate,
    required this.currency,
    required this.bio,
    required this.isVerified,
    required this.isOnline,
    required this.jobsCompleted,
    required this.responseTime,
    required this.skills,
    required this.packages,
    required this.reviews,
    this.isFavorite = false,
    this.cancellationRate = 0.05,
    this.onTimeScore = 90.0,
    this.experienceYears = 3,
    this.specialization = 'intermediate',
    this.availableSlots = const ['Today 3PM', 'Tomorrow 9AM', 'Tomorrow 2PM'],
    this.currentJobs = 0,
    this.maxCapacity = 3,
  });

  double distanceTo(double userLat, double userLng) {
    const R = 6371.0;
    final dLat = _toRad(lat - userLat);
    final dLng = _toRad(lng - userLng);
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_toRad(userLat)) * cos(_toRad(lat)) * sin(dLng / 2) * sin(dLng / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return R * c;
  }

  double _toRad(double deg) => deg * pi / 180;

  bool get isAvailable => currentJobs < maxCapacity;

  // 6-factor weighted match score (higher = better match)
  double matchScore({
    required double userLat,
    required double userLng,
    required String complexity,
    required String urgency,
  }) {
    final dist = distanceTo(userLat, userLng);
    final distScore = (1 - (dist / 50).clamp(0, 1)) * 25;         // 25pts
    final ratingScore = ((rating - 3) / 2).clamp(0, 1) * 20;     // 20pts
    final onTimeS = (onTimeScore / 100) * 15;                      // 15pts
    final cancelS = (1 - cancellationRate) * 15;                   // 15pts
    final priceScore = (1 - (hourlyRate / 5000).clamp(0, 1)) * 10; // 10pts
    final specMap = {'basic': 0, 'intermediate': 1, 'advanced': 2, 'expert': 3};
    final needMap = {'basic': 0, 'intermediate': 1, 'complex': 2};
    final specDiff = (specMap[specialization]! - needMap[complexity]!).abs();
    final specScore = (1 - specDiff / 3) * 10;                    // 10pts
    final availScore = isAvailable ? 5.0 : 0.0;                   // 5pts
    return distScore + ratingScore + onTimeS + cancelS + priceScore + specScore + availScore;
  }

  String get formattedRate => '$currency ${hourlyRate.toStringAsFixed(0)}/hr';
}

class Booking {
  final String id;
  final String providerId;
  final String providerName;
  final String providerInitials;
  final Color providerAvatarColor;
  final String categoryName;
  final String serviceName;
  final DateTime scheduledDate;
  final String address;
  final String description;
  BookingStatus status;
  final double totalAmount;
  final String currency;
  bool isReviewed;

  Booking({
    required this.id,
    required this.providerId,
    required this.providerName,
    required this.providerInitials,
    required this.providerAvatarColor,
    required this.categoryName,
    required this.serviceName,
    required this.scheduledDate,
    required this.address,
    required this.description,
    required this.status,
    required this.totalAmount,
    required this.currency,
    this.isReviewed = false,
  });
}

enum BookingStatus { pending, confirmed, inProgress, completed, cancelled }

extension BookingStatusX on BookingStatus {
  String get label {
    switch (this) {
      case BookingStatus.pending:
        return 'Pending';
      case BookingStatus.confirmed:
        return 'Confirmed';
      case BookingStatus.inProgress:
        return 'In Progress';
      case BookingStatus.completed:
        return 'Completed';
      case BookingStatus.cancelled:
        return 'Cancelled';
    }
  }

  Color get color {
    switch (this) {
      case BookingStatus.pending:
        return const Color(0xFFF59E0B);
      case BookingStatus.confirmed:
        return const Color(0xFF3B82F6);
      case BookingStatus.inProgress:
        return const Color(0xFF8B5CF6);
      case BookingStatus.completed:
        return const Color(0xFF10B981);
      case BookingStatus.cancelled:
        return const Color(0xFFEF4444);
    }
  }
}

class ChatMessage {
  final String id;
  final String senderId;
  final String text;
  final DateTime timestamp;
  final bool isMe;

  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.text,
    required this.timestamp,
    required this.isMe,
  });
}

class ChatConversation {
  final String id;
  final String otherPersonName;
  final String otherPersonInitials;
  final Color otherPersonColor;
  final String lastMessage;
  final DateTime lastMessageTime;
  final int unreadCount;
  final bool isOnline;

  const ChatConversation({
    required this.id,
    required this.otherPersonName,
    required this.otherPersonInitials,
    required this.otherPersonColor,
    required this.lastMessage,
    required this.lastMessageTime,
    required this.unreadCount,
    required this.isOnline,
  });
}

class CountryModel {
  final String name;
  final String code;
  final String flag;
  final String currency;
  final List<CityModel> cities;

  const CountryModel({
    required this.name,
    required this.code,
    required this.flag,
    required this.currency,
    required this.cities,
  });

  @override
  bool operator ==(Object other) => other is CountryModel && other.code == code;

  @override
  int get hashCode => code.hashCode;
}

class CityModel {
  final String name;
  final double lat;
  final double lng;

  const CityModel({required this.name, required this.lat, required this.lng});

  @override
  bool operator ==(Object other) => other is CityModel && other.name == name;

  @override
  int get hashCode => name.hashCode;
}
