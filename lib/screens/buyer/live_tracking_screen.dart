import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/models.dart';
import '../../services/notification_service.dart';
import '../../services/supabase_service.dart';
import '../../theme/app_theme.dart';

class LiveTrackingScreen extends StatefulWidget {
  final ServiceProvider provider;
  final int estimatedMinutes;
  final String? bookingId;

  const LiveTrackingScreen({
    super.key,
    required this.provider,
    required this.estimatedMinutes,
    this.bookingId,
  });

  @override
  State<LiveTrackingScreen> createState() => _LiveTrackingScreenState();
}

class _LiveTrackingScreenState extends State<LiveTrackingScreen>
    with TickerProviderStateMixin {
  // Real user GPS coords
  double _userLat = 24.8607;
  double _userLng = 67.0011;
  bool _locationReady = false;

  // Provider simulated position (starts ~3.2 km away)
  late double _provStartLat;
  late double _provStartLng;
  double _currentProvLat = 0;
  double _currentProvLng = 0;

  double _distanceKm = 3.2;
  bool _nearbyNotified = false;
  bool _arrivedNotified = false;

  // Animation progress 0.0 → 1.0 over estimatedMinutes
  late AnimationController _moveController;
  late Animation<double> _moveAnim;
  late AnimationController _pulseController;
  late Animation<double> _pulseAnim;

  Timer? _countdownTimer;
  Timer? _publishTimer;
  RealtimeChannel? _providerLocationChannel;
  int _minutesLeft = 0;
  int _secondsLeft = 0;

  final List<_Step> _steps = [
    _Step('Request Accepted', 'Provider confirmed your booking', true),
    _Step('On the Way', 'Heading to your location', true),
    _Step('Nearby', 'Less than 1 km away', false),
    _Step('Arrived', 'Provider has arrived', false),
  ];

  @override
  void initState() {
    super.initState();
    _minutesLeft = widget.estimatedMinutes;

    _pulseController =
        AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))
          ..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 0.8, end: 1.2)
        .animate(CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut));

    _moveController = AnimationController(
      vsync: this,
      duration: Duration(minutes: widget.estimatedMinutes.clamp(1, 10)),
    );
    _moveAnim = CurvedAnimation(parent: _moveController, curve: Curves.easeInOut);

    _moveController.addListener(_onMoveUpdate);
    _moveController.addStatusListener(_onMoveStatus);

    _startCountdown();
    _initLocation();
  }

  Future<void> _initLocation() async {
    try {
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm != LocationPermission.deniedForever &&
          perm != LocationPermission.denied) {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 10),
          ),
        );
        _userLat = pos.latitude;
        _userLng = pos.longitude;
      }
    } catch (_) {
      // keep fallback coords
    }

    // Provider starts ~3.2 km northeast of user
    _provStartLat = _userLat + 0.018; // ~2 km north
    _provStartLng = _userLng + 0.022; // ~2.4 km east
    _currentProvLat = _provStartLat;
    _currentProvLng = _provStartLng;
    _distanceKm = _haversine(_userLat, _userLng, _provStartLat, _provStartLng);

    if (mounted) setState(() => _locationReady = true);
    _moveController.forward();

    // Publish buyer GPS to Supabase every 5 seconds
    if (widget.bookingId != null && SupabaseService.isConfigured) {
      _publishTimer = Timer.periodic(const Duration(seconds: 5), (_) {
        SupabaseService.publishBuyerLocation(
          bookingId: widget.bookingId!,
          lat: _userLat,
          lng: _userLng,
        );
      });

      // Subscribe to real provider location (if provider app is online)
      _providerLocationChannel = SupabaseService.subscribeToProviderLocation(
        widget.bookingId!,
        (lat, lng) {
          if (!mounted) return;
          final realDist = _haversine(_userLat, _userLng, lat, lng);
          setState(() {
            _currentProvLat = lat;
            _currentProvLng = lng;
            _distanceKm = realDist;
          });
          if (!_nearbyNotified && realDist <= 1.0) {
            _nearbyNotified = true;
            NotificationService.showProviderNearby(
              providerName: widget.provider.name,
              distanceKm: realDist,
            );
            setState(() {
              _steps[2] = _Step(_steps[2].title, _steps[2].subtitle, true);
            });
            _showNearbyBanner();
          }
        },
      );
    }
  }

  void _onMoveUpdate() {
    if (!_locationReady) return;
    final t = _moveAnim.value;

    // Interpolate provider position toward user
    _currentProvLat = _provStartLat + (_userLat - _provStartLat) * t;
    _currentProvLng = _provStartLng + (_userLng - _provStartLng) * t;
    _distanceKm = _haversine(_userLat, _userLng, _currentProvLat, _currentProvLng);

    // 1 km threshold notification
    if (!_nearbyNotified && _distanceKm <= 1.0) {
      _nearbyNotified = true;
      NotificationService.showProviderNearby(
        providerName: widget.provider.name,
        distanceKm: _distanceKm,
      );
      setState(() {
        _steps[2] = _Step(_steps[2].title, _steps[2].subtitle, true);
      });
      _showNearbyBanner();
    }

    if (mounted) setState(() {});
  }

  void _onMoveStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && !_arrivedNotified) {
      _arrivedNotified = true;
      NotificationService.showProviderArrived(widget.provider.name);
      setState(() {
        _steps[3] = _Step(_steps[3].title, _steps[3].subtitle, true);
      });
    }
  }

  void _startCountdown() {
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        if (_secondsLeft > 0) {
          _secondsLeft--;
        } else if (_minutesLeft > 0) {
          _minutesLeft--;
          _secondsLeft = 59;
        }
      });
    });
  }

  void _showNearbyBanner() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 4),
        backgroundColor: AppColors.primary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        content: Row(
          children: [
            const Icon(Icons.location_on, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Provider is Nearby!',
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 14)),
                  Text('${widget.provider.name} is under 1 km away!',
                      style: const TextStyle(color: Colors.white70, fontSize: 12)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  double _haversine(double lat1, double lng1, double lat2, double lng2) {
    const r = 6371.0;
    final dLat = (lat2 - lat1) * pi / 180;
    final dLng = (lng2 - lng1) * pi / 180;
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(lat1 * pi / 180) *
            cos(lat2 * pi / 180) *
            sin(dLng / 2) *
            sin(dLng / 2);
    return r * 2 * atan2(sqrt(a), sqrt(1 - a));
  }

  @override
  void dispose() {
    _moveController.removeListener(_onMoveUpdate);
    _moveController.removeStatusListener(_onMoveStatus);
    _moveController.stop();
    _moveController.dispose();
    _pulseController.stop();
    _pulseController.dispose();
    _countdownTimer?.cancel();
    _publishTimer?.cancel();
    _providerLocationChannel?.unsubscribe();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Live Tracking'),
        actions: [
          IconButton(
            icon: const Icon(Icons.call_outlined),
            onPressed: () => launchUrl(Uri.parse('tel:03001234567')),
          ),
          IconButton(
              icon: const Icon(Icons.chat_bubble_outline), onPressed: () {}),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            flex: 3,
            child: _MapView(
              moveAnim: _moveAnim,
              pulseAnim: _pulseAnim,
              provider: widget.provider,
              distanceKm: _distanceKm,
              locationReady: _locationReady,
              userLat: _userLat,
              userLng: _userLng,
            ),
          ),
          Expanded(
            flex: 2,
            child: Container(
              decoration: const BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                          color: AppColors.divider,
                          borderRadius: BorderRadius.circular(2))),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Estimated Arrival',
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary)),
                              const SizedBox(height: 4),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '$_minutesLeft',
                                    style: const TextStyle(
                                        fontSize: 36,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.primary),
                                  ),
                                  const SizedBox(width: 4),
                                  Padding(
                                    padding:
                                        const EdgeInsets.only(bottom: 6),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text('min',
                                            style: TextStyle(
                                                fontSize: 14,
                                                color:
                                                    AppColors.textSecondary)),
                                        Text(
                                            '${_secondsLeft.toString().padLeft(2, '0')} sec',
                                            style: const TextStyle(
                                                fontSize: 11,
                                                color: AppColors.textLight)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Container(width: 1, height: 50, color: AppColors.divider),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 22,
                                backgroundColor: widget.provider.avatarColor,
                                child: Text(widget.provider.initials,
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700)),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(widget.provider.name,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13),
                                        overflow: TextOverflow.ellipsis),
                                    Row(children: [
                                      const Icon(Icons.star,
                                          color: AppColors.star, size: 12),
                                      const SizedBox(width: 2),
                                      Text('${widget.provider.rating}',
                                          style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600)),
                                    ]),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 24),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      children: _steps
                          .asMap()
                          .entries
                          .map((e) => _StepTile(
                              step: e.value,
                              index: e.key,
                              total: _steps.length))
                          .toList(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Map View ─────────────────────────────────────────────────────────────────

class _MapView extends StatelessWidget {
  final Animation<double> moveAnim;
  final Animation<double> pulseAnim;
  final ServiceProvider provider;
  final double distanceKm;
  final bool locationReady;
  final double userLat;
  final double userLng;

  const _MapView({
    required this.moveAnim,
    required this.pulseAnim,
    required this.provider,
    required this.distanceKm,
    required this.locationReady,
    required this.userLat,
    required this.userLng,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: moveAnim,
      builder: (ctx, _) {
        return CustomPaint(
          painter: _MapPainter(progress: moveAnim.value, provider: provider),
          child: AnimatedBuilder(
            animation: pulseAnim,
            builder: (_, __) => Stack(
              children: [
                // User location pulse ring
                Positioned(
                  bottom: 60,
                  right: 80,
                  child: Transform.scale(
                    scale: pulseAnim.value,
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.18),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
                // User pin
                Positioned(
                  bottom: 66,
                  right: 86,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: const BoxDecoration(
                        color: AppColors.primary, shape: BoxShape.circle),
                    child: const Icon(Icons.person, color: Colors.white, size: 14),
                  ),
                ),
                // "You" label
                Positioned(
                  bottom: 42,
                  right: 72,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text('You',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w700)),
                  ),
                ),

                // Provider moving marker
                Positioned(
                  bottom: 60 + (moveAnim.value * 130),
                  right: 80 + (moveAnim.value * 160),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: provider.avatarColor,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: [
                            BoxShadow(
                                color: provider.avatarColor
                                    .withValues(alpha: 0.5),
                                blurRadius: 12,
                                spreadRadius: 2)
                          ],
                        ),
                        child: Center(
                          child: Text(provider.initials,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13)),
                        ),
                      ),
                      Container(width: 2, height: 6, color: provider.avatarColor),
                      Container(
                          width: 8,
                          height: 4,
                          decoration: BoxDecoration(
                              color:
                                  provider.avatarColor.withValues(alpha: 0.5),
                              borderRadius: BorderRadius.circular(4))),
                    ],
                  ),
                ),

                // Distance badge (top left)
                Positioned(
                  top: 16,
                  left: 16,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                            color: Colors.black.withValues(alpha: 0.1),
                            blurRadius: 8)
                      ],
                    ),
                    child: Row(children: [
                      Icon(Icons.navigation,
                          color: distanceKm <= 1.0
                              ? AppColors.secondary
                              : AppColors.primary,
                          size: 16),
                      const SizedBox(width: 6),
                      Text(
                        distanceKm < 0.1
                            ? 'Arrived!'
                            : '${distanceKm.toStringAsFixed(1)} km away',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: distanceKm <= 1.0
                                ? AppColors.secondary
                                : AppColors.textPrimary),
                      ),
                    ]),
                  ),
                ),

                // Location coords badge (top right)
                if (locationReady)
                  Positioned(
                    top: 16,
                    right: 16,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${userLat.toStringAsFixed(4)}° N',
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w600),
                          ),
                          Text(
                            '${userLng.toStringAsFixed(4)}° E',
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 10),
                          ),
                        ],
                      ),
                    ),
                  ),

                // Nearby pulse overlay
                if (distanceKm <= 1.0 && distanceKm > 0.05)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: AnimatedBuilder(
                        animation: pulseAnim,
                        builder: (_, __) => Container(
                          decoration: BoxDecoration(
                            gradient: RadialGradient(
                              center: const Alignment(0.6, 0.5),
                              radius: 0.8,
                              colors: [
                                AppColors.secondary
                                    .withValues(alpha: 0.08 * pulseAnim.value),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ─── Map Painter ──────────────────────────────────────────────────────────────

class _MapPainter extends CustomPainter {
  final double progress;
  final ServiceProvider provider;

  _MapPainter({required this.progress, required this.provider});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
        Rect.fromLTWH(0, 0, size.width, size.height),
        Paint()..color = const Color(0xFFE8EAF0));

    final roadPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 18
      ..strokeCap = StrokeCap.round;
    final roadLinePaint = Paint()
      ..color = const Color(0xFFCDD0DA)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    final blockPaint = Paint()..color = const Color(0xFFD4D8E4);
    final parkPaint = Paint()..color = const Color(0xFFC8E6C9);

    final rects = [
      Rect.fromLTWH(20, 20, 100, 70),
      Rect.fromLTWH(140, 20, 80, 70),
      Rect.fromLTWH(240, 20, 90, 70),
      Rect.fromLTWH(20, 130, 80, 90),
      Rect.fromLTWH(20, 240, 120, 80),
      Rect.fromLTWH(160, 130, 100, 90),
      Rect.fromLTWH(200, 240, 140, 80),
    ];
    for (final r in rects) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(r, const Radius.circular(6)), blockPaint);
    }
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(280, 130, 70, 90), const Radius.circular(6)),
        parkPaint);

    canvas.drawLine(Offset(0, 100), Offset(size.width, 100), roadPaint);
    canvas.drawLine(Offset(0, 210), Offset(size.width, 210), roadPaint);
    canvas.drawLine(Offset(0, 330), Offset(size.width, 330), roadPaint);
    canvas.drawLine(Offset(120, 0), Offset(120, size.height), roadPaint);
    canvas.drawLine(Offset(240, 0), Offset(240, size.height), roadPaint);

    _drawDashedLine(
        canvas, Offset(0, 100), Offset(size.width, 100), roadLinePaint);
    _drawDashedLine(
        canvas, Offset(120, 0), Offset(120, size.height), roadLinePaint);
    _drawDashedLine(
        canvas, Offset(240, 0), Offset(240, size.height), roadLinePaint);

    final routePaint = Paint()
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final fullPath = Path()
      ..moveTo(size.width - 80, size.height - 60)
      ..lineTo(120, size.height - 60)
      ..lineTo(120, 100)
      ..lineTo(size.width - 80, 100);
    canvas.drawPath(fullPath,
        routePaint..color = AppColors.primary.withValues(alpha: 0.25));

    // Traveled portion in solid blue
    final traveledPath = Path()
      ..moveTo(size.width - 80, size.height - 60)
      ..lineTo(max(size.width - 80 - progress * 200, 120), size.height - 60);
    canvas.drawPath(traveledPath, routePaint..color = AppColors.primary);
  }

  void _drawDashedLine(
      Canvas canvas, Offset start, Offset end, Paint paint) {
    final dist = (end - start).distance;
    const dashLen = 10.0;
    const gapLen = 8.0;
    var traveled = 0.0;
    final dir = (end - start) / dist;
    while (traveled < dist) {
      final a = start + dir * traveled;
      final b = start + dir * min(traveled + dashLen, dist);
      canvas.drawLine(a, b, paint);
      traveled += dashLen + gapLen;
    }
  }

  @override
  bool shouldRepaint(_MapPainter old) => old.progress != progress;
}

// ─── Step Widgets ─────────────────────────────────────────────────────────────

class _Step {
  final String title;
  final String subtitle;
  final bool completed;
  const _Step(this.title, this.subtitle, this.completed);
}

class _StepTile extends StatelessWidget {
  final _Step step;
  final int index;
  final int total;

  const _StepTile(
      {required this.step, required this.index, required this.total});

  @override
  Widget build(BuildContext context) {
    final isLast = index == total - 1;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: step.completed ? AppColors.success : AppColors.divider,
                shape: BoxShape.circle,
              ),
              child: step.completed
                  ? const Icon(Icons.check, color: Colors.white, size: 13)
                  : Container(
                      width: 8,
                      height: 8,
                      margin: const EdgeInsets.all(7),
                      decoration: const BoxDecoration(
                          color: AppColors.textLight, shape: BoxShape.circle)),
            ),
            if (!isLast)
              Container(
                  width: 2,
                  height: 30,
                  color: step.completed
                      ? AppColors.success.withValues(alpha: 0.4)
                      : AppColors.divider),
          ],
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(step.title,
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: step.completed
                              ? AppColors.textPrimary
                              : AppColors.textLight)),
                  Text(step.subtitle,
                      style: const TextStyle(
                          fontSize: 11, color: AppColors.textSecondary)),
                ]),
          ),
        ),
      ],
    );
  }
}
