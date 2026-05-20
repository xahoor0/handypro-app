import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../data/mock_data.dart';
import '../../models/models.dart';
import '../../providers/app_provider.dart';
import '../../services/notification_service.dart';
import '../../services/supabase_service.dart';
import '../../theme/app_theme.dart';
import 'live_tracking_screen.dart';

// ─── Emergency Type Model ──────────────────────────────────────────────────────

class _EmergencyType {
  final String name;
  final IconData icon;
  final String desc;
  final Color color;
  final String categoryId;
  const _EmergencyType(this.name, this.icon, this.desc, this.color, this.categoryId);
}

// ─── Screen ───────────────────────────────────────────────────────────────────

class EmergencySOSScreen extends StatefulWidget {
  const EmergencySOSScreen({super.key});

  @override
  State<EmergencySOSScreen> createState() => _EmergencySOSScreenState();
}

class _EmergencySOSScreenState extends State<EmergencySOSScreen>
    with TickerProviderStateMixin {
  int? _selectedType;
  ServiceProvider? _bookedProvider;
  String? _bookedPackageName;
  double _bookedAmount = 0;
  int _remainingSec = 30 * 60;
  Timer? _countdownTimer;

  late AnimationController _pulseCtrl;
  late Animation<double> _pulseAnim;

  static const _kUserLat = 24.8607;
  static const _kUserLng = 67.0011;

  final _types = const [
    _EmergencyType('Water Flood', Icons.water_damage_outlined, 'Burst pipe / flooding', Color(0xFF3B82F6), 'plumbing'),
    _EmergencyType('Power Outage', Icons.flash_off_outlined, 'No electricity / short circuit', Color(0xFFF59E0B), 'electrical'),
    _EmergencyType('Gas Leak', Icons.gas_meter_outlined, 'Smell of gas / leak', Color(0xFFEF4444), 'plumbing'),
    _EmergencyType('Broken Lock', Icons.lock_open_outlined, 'Locked out / broken lock', Color(0xFF8B5CF6), 'security'),
    _EmergencyType('AC Emergency', Icons.ac_unit_outlined, 'AC breakdown in heat', Color(0xFF06B6D4), 'ac_repair'),
    _EmergencyType('Sewage Issue', Icons.plumbing_outlined, 'Drain blocked / overflow', Color(0xFF92400E), 'plumbing'),
  ];

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
      ..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 0.92, end: 1.08)
        .animate(CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _pulseCtrl.stop();
    _pulseCtrl.dispose();
    _countdownTimer?.cancel();
    super.dispose();
  }

  List<ServiceProvider> _providersForType(int typeIndex) {
    final catId = _types[typeIndex].categoryId;
    var list = MockData.providers.where((p) => p.categoryId == catId).toList();
    if (list.isEmpty) list = MockData.providers.toList();
    list.sort((a, b) =>
        a.distanceTo(_kUserLat, _kUserLng).compareTo(b.distanceTo(_kUserLat, _kUserLng)));
    return list.take(5).toList();
  }

  void _onSelectType(int i) => setState(() => _selectedType = i);

  void _showBookingSheet(ServiceProvider provider) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _EmergencyBookingSheet(
        provider: provider,
        emergencyType: _types[_selectedType!],
        onConfirm: (pkg) => _confirmBooking(provider, pkg),
      ),
    );
  }

  Future<void> _confirmBooking(ServiceProvider provider, ServicePackage pkg) async {
    final appProvider = context.read<AppProvider>();
    final bookingId = 'sos${DateTime.now().millisecondsSinceEpoch}';
    final emergencyType = _types[_selectedType!];
    final total = pkg.price + 500;

    final booking = Booking(
      id: bookingId,
      providerId: provider.id,
      providerName: provider.name,
      providerInitials: provider.initials,
      providerAvatarColor: provider.avatarColor,
      categoryName: provider.categoryName,
      serviceName: '🚨 Emergency — ${emergencyType.name} (${pkg.name})',
      scheduledDate: DateTime.now(),
      address: appProvider.locationLabel,
      description: emergencyType.desc,
      status: BookingStatus.confirmed,
      totalAmount: total,
      currency: provider.currency,
    );

    await appProvider.addBooking(booking);

    // Fire-and-forget — never await network calls in booking flow
    if (SupabaseService.isConfigured && SupabaseService.isLoggedIn) {
      SupabaseService.sendMessage(
        bookingId: bookingId,
        message: '🚨 EMERGENCY BOOKING: ${emergencyType.name} — Please arrive within 30 minutes.',
        senderName: appProvider.userName,
      ).catchError((_) {});
    }

    NotificationService.showStatusUpdate(
      bookingId: bookingId,
      status: 'inProgress',
      providerName: provider.name,
      serviceName: emergencyType.name,
    ).catchError((_) {});

    if (!mounted) return;

    setState(() {
      _bookedProvider = provider;
      _bookedPackageName = '${emergencyType.name} — ${pkg.name}';
      _bookedAmount = total;
      _remainingSec = 30 * 60;
    });

    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_remainingSec > 0) setState(() => _remainingSec--);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: const Color(0xFFDC2626),
        foregroundColor: Colors.white,
        title: const Text('Emergency SOS',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
        leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios, color: Colors.white),
            onPressed: () => Navigator.pop(context)),
      ),
      body: _bookedProvider != null
          ? _ConfirmedView(
              provider: _bookedProvider!,
              emergencyType: _types[_selectedType!],
              serviceName: _bookedPackageName!,
              totalAmount: _bookedAmount,
              remainingSec: _remainingSec,
            )
          : _SelectView(
              types: _types,
              selectedType: _selectedType,
              pulseAnim: _pulseAnim,
              onSelectType: _onSelectType,
              providersForType: _selectedType != null ? _providersForType(_selectedType!) : [],
              onBookProvider: _showBookingSheet,
            ),
    );
  }
}

// ─── Select View ──────────────────────────────────────────────────────────────

class _SelectView extends StatelessWidget {
  final List<_EmergencyType> types;
  final int? selectedType;
  final Animation<double> pulseAnim;
  final void Function(int) onSelectType;
  final List<ServiceProvider> providersForType;
  final void Function(ServiceProvider) onBookProvider;

  const _SelectView({
    required this.types,
    required this.selectedType,
    required this.pulseAnim,
    required this.onSelectType,
    required this.providersForType,
    required this.onBookProvider,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Pulsing SOS banner
        ScaleTransition(
          scale: pulseAnim,
          child: Container(
            margin: const EdgeInsets.only(bottom: 20),
            padding: const EdgeInsets.symmetric(vertical: 20),
            decoration: BoxDecoration(
              color: const Color(0xFFDC2626),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                    color: const Color(0xFFDC2626).withValues(alpha: 0.4),
                    blurRadius: 24,
                    spreadRadius: 4)
              ],
            ),
            child: const Column(children: [
              Icon(Icons.emergency_rounded, color: Colors.white, size: 48),
              SizedBox(height: 8),
              Text('Emergency Services',
                  style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
              SizedBox(height: 4),
              Text('Professional at your door in 30 minutes',
                  style: TextStyle(color: Colors.white70, fontSize: 13)),
            ]),
          ),
        ),

        // Emergency type grid
        const Text('1. Select Emergency Type',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 1.65,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
          ),
          itemCount: types.length,
          itemBuilder: (_, i) {
            final t = types[i];
            final selected = selectedType == i;
            return GestureDetector(
              onTap: () => onSelectType(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: selected ? t.color.withValues(alpha: 0.12) : AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: selected ? t.color : AppColors.divider,
                      width: selected ? 2 : 1),
                  boxShadow: selected
                      ? [BoxShadow(color: t.color.withValues(alpha: 0.2), blurRadius: 10)]
                      : null,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(t.icon, color: selected ? t.color : AppColors.textSecondary, size: 26),
                    const SizedBox(height: 6),
                    Text(t.name,
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: selected ? t.color : AppColors.textPrimary)),
                    Text(t.desc,
                        style: const TextStyle(fontSize: 10, color: AppColors.textLight),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
            );
          },
        ),

        // Provider list (shows after type selected)
        AnimatedSize(
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOut,
          child: selectedType == null
              ? const SizedBox.shrink()
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 24),
                    Row(children: [
                      const Text('2. Choose a Provider Nearby',
                          style: TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                            color: AppColors.success.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8)),
                        child: const Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.circle, color: AppColors.success, size: 8),
                          SizedBox(width: 4),
                          Text('Available Now',
                              style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.success,
                                  fontWeight: FontWeight.w600)),
                        ]),
                      ),
                    ]),
                    const SizedBox(height: 10),
                    if (providersForType.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Center(
                          child: Text('No providers available right now.',
                              style: TextStyle(color: AppColors.textSecondary)),
                        ),
                      )
                    else
                      ...providersForType.map((p) => _ProviderBookTile(
                            provider: p,
                            onBook: () => onBookProvider(p),
                          )),
                  ],
                ),
        ),

        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFFECACA))),
          child: const Row(children: [
            Icon(Icons.info_outline, color: Color(0xFFDC2626), size: 18),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Emergency pricing applies: +PKR 500 urgency fee.\nProvider reaches within 30 minutes.',
                style: TextStyle(fontSize: 12, color: Color(0xFFDC2626), height: 1.5),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

// ─── Provider Tile with Book button ───────────────────────────────────────────

class _ProviderBookTile extends StatelessWidget {
  final ServiceProvider provider;
  final VoidCallback onBook;
  const _ProviderBookTile({required this.provider, required this.onBook});

  @override
  Widget build(BuildContext context) {
    final dist = provider.distanceTo(24.8607, 67.0011);
    final eta = (dist / 30 * 60).toInt().clamp(5, 30);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.divider, width: 0.8),
        boxShadow: AppColors.softShadow,
      ),
      child: Row(children: [
        CircleAvatar(
          radius: 24,
          backgroundColor: provider.avatarColor,
          child: Text(provider.initials,
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(provider.name,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              if (provider.isVerified) ...[
                const SizedBox(width: 4),
                const Icon(Icons.verified, color: AppColors.verified, size: 14),
              ],
            ]),
            const SizedBox(height: 2),
            Row(children: [
              const Icon(Icons.star, color: AppColors.star, size: 12),
              const SizedBox(width: 2),
              Text('${provider.rating}',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
              const SizedBox(width: 8),
              const Icon(Icons.location_on_outlined, color: AppColors.textLight, size: 12),
              Text('${dist.toStringAsFixed(1)} km',
                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
            ]),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8)),
            child: Text('~$eta min',
                style: const TextStyle(
                    fontSize: 11, color: AppColors.success, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 6),
          GestureDetector(
            onTap: onBook,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                  color: const Color(0xFFDC2626),
                  borderRadius: BorderRadius.circular(10)),
              child: const Text('Book Now',
                  style: TextStyle(
                      color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
            ),
          ),
        ]),
      ]),
    );
  }
}

// ─── Emergency Booking Bottom Sheet ───────────────────────────────────────────

class _EmergencyBookingSheet extends StatefulWidget {
  final ServiceProvider provider;
  final _EmergencyType emergencyType;
  final Future<void> Function(ServicePackage pkg) onConfirm;

  const _EmergencyBookingSheet({
    required this.provider,
    required this.emergencyType,
    required this.onConfirm,
  });

  @override
  State<_EmergencyBookingSheet> createState() => _EmergencyBookingSheetState();
}

class _EmergencyBookingSheetState extends State<_EmergencyBookingSheet> {
  int _selectedPkg = 0;
  bool _loading = false;

  double get _total => widget.provider.packages[_selectedPkg].price + 500;

  @override
  Widget build(BuildContext context) {
    final pkgs = widget.provider.packages;
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(
          20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Handle
          Center(
            child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                    color: AppColors.divider,
                    borderRadius: BorderRadius.circular(2))),
          ),

          // Emergency badge
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFECACA))),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(widget.emergencyType.icon,
                    color: widget.emergencyType.color, size: 18),
                const SizedBox(width: 8),
                Text(widget.emergencyType.name,
                    style: TextStyle(
                        color: widget.emergencyType.color,
                        fontWeight: FontWeight.w700,
                        fontSize: 14)),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                      color: const Color(0xFFDC2626),
                      borderRadius: BorderRadius.circular(6)),
                  child: const Text('NOW',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Provider info
          Row(children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: widget.provider.avatarColor,
              child: Text(widget.provider.initials,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Text(widget.provider.name,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  if (widget.provider.isVerified) ...[
                    const SizedBox(width: 4),
                    const Icon(Icons.verified, color: AppColors.verified, size: 15),
                  ],
                ]),
                Text(widget.provider.categoryName,
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              ]),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Row(children: [
                const Icon(Icons.star, color: AppColors.star, size: 14),
                const SizedBox(width: 2),
                Text('${widget.provider.rating}',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ]),
              Container(
                margin: const EdgeInsets.only(top: 4),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8)),
                child: const Text('~25 min',
                    style: TextStyle(
                        fontSize: 11, color: AppColors.success, fontWeight: FontWeight.w700)),
              ),
            ]),
          ]),

          const SizedBox(height: 20),
          const Text('Select Service Package',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),

          // Package selection (price only, no scheduling)
          ...pkgs.asMap().entries.map((e) {
            final sel = _selectedPkg == e.key;
            return GestureDetector(
              onTap: () => setState(() => _selectedPkg = e.key),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: sel
                      ? const Color(0xFFDC2626).withValues(alpha: 0.05)
                      : AppColors.background,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: sel ? const Color(0xFFDC2626) : AppColors.divider,
                      width: sel ? 2 : 1),
                ),
                child: Row(children: [
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: sel ? const Color(0xFFDC2626) : Colors.transparent,
                      border: Border.all(
                          color: sel ? const Color(0xFFDC2626) : AppColors.divider,
                          width: 2),
                    ),
                    child: sel
                        ? const Icon(Icons.check, color: Colors.white, size: 13)
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(e.value.name,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 13)),
                      Text(e.value.description,
                          style: const TextStyle(
                              fontSize: 11, color: AppColors.textSecondary)),
                    ]),
                  ),
                  Text('PKR ${e.value.price.toStringAsFixed(0)}',
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: sel
                              ? const Color(0xFFDC2626)
                              : AppColors.textPrimary)),
                ]),
              ),
            );
          }),

          const SizedBox(height: 12),
          // Price summary
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.divider)),
            child: Column(children: [
              _PriceRow('Service', 'PKR ${pkgs[_selectedPkg].price.toStringAsFixed(0)}'),
              _PriceRow('Emergency Fee', 'PKR 500',
                  color: const Color(0xFFDC2626)),
              const Divider(height: 16),
              _PriceRow('Total', 'PKR ${_total.toStringAsFixed(0)}', bold: true),
            ]),
          ),
          const SizedBox(height: 16),

          // Timing info
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFBBF7D0))),
            child: const Row(children: [
              Icon(Icons.access_time_rounded, color: AppColors.success, size: 18),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Provider will be scheduled for RIGHT NOW — no date/time needed. Estimated arrival: 30 minutes.',
                  style: TextStyle(fontSize: 12, color: AppColors.success, height: 1.4),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 20),

          // Confirm button
          ElevatedButton.icon(
            onPressed: _loading
                ? null
                : () async {
                    setState(() => _loading = true);
                    final nav = Navigator.of(context);
                    try {
                      await widget.onConfirm(pkgs[_selectedPkg]);
                    } catch (_) {}
                    if (mounted) nav.pop();
                  },
            icon: _loading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.emergency_rounded, size: 20),
            label: Text(_loading ? 'Booking...' : 'Confirm Emergency Booking'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              minimumSize: const Size(double.infinity, 54),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Confirmed View ────────────────────────────────────────────────────────────

class _ConfirmedView extends StatelessWidget {
  final ServiceProvider provider;
  final _EmergencyType emergencyType;
  final String serviceName;
  final double totalAmount;
  final int remainingSec;

  const _ConfirmedView({
    required this.provider,
    required this.emergencyType,
    required this.serviceName,
    required this.totalAmount,
    required this.remainingSec,
  });

  String get _timeLabel {
    final m = remainingSec ~/ 60;
    final s = remainingSec % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  double get _progress {
    const total = 30 * 60;
    return 1 - (remainingSec / total);
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        // Success header
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
              color: const Color(0xFFDC2626),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                    color: const Color(0xFFDC2626).withValues(alpha: 0.35),
                    blurRadius: 20,
                    offset: const Offset(0, 8))
              ]),
          child: Column(children: [
            const Icon(Icons.check_circle_rounded, color: Colors.white, size: 56),
            const SizedBox(height: 10),
            const Text('Emergency Booked!',
                style: TextStyle(
                    color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('${provider.name} is on the way',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 14)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(emergencyType.icon, color: Colors.white, size: 16),
                const SizedBox(width: 6),
                Text(emergencyType.name,
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 20),

        // Countdown
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.divider)),
          child: Column(children: [
            const Text('Arriving In',
                style: TextStyle(
                    fontSize: 13, color: AppColors.textSecondary, fontWeight: FontWeight.w500)),
            const SizedBox(height: 6),
            Text(
              _timeLabel,
              style: const TextStyle(
                  fontSize: 48,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFDC2626),
                  letterSpacing: 2),
            ),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: _progress,
                minHeight: 10,
                backgroundColor: AppColors.divider,
                valueColor:
                    const AlwaysStoppedAnimation(Color(0xFFDC2626)),
              ),
            ),
            const SizedBox(height: 10),
            const Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('Assigned', style: TextStyle(fontSize: 11, color: Color(0xFFDC2626), fontWeight: FontWeight.w600)),
              Text('On Way', style: TextStyle(fontSize: 11, color: AppColors.textLight)),
              Text('Nearby', style: TextStyle(fontSize: 11, color: AppColors.textLight)),
              Text('Arrived', style: TextStyle(fontSize: 11, color: AppColors.textLight)),
            ]),
          ]),
        ),
        const SizedBox(height: 16),

        // Provider card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.divider)),
          child: Row(children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: provider.avatarColor,
              child: Text(provider.initials,
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(provider.name,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                Text(provider.categoryName,
                    style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                Row(children: [
                  const Icon(Icons.star, color: AppColors.star, size: 13),
                  const SizedBox(width: 2),
                  Text('${provider.rating}',
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                ]),
              ]),
            ),
            Column(children: [
              GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => LiveTrackingScreen(
                        provider: provider, estimatedMinutes: 30),
                  ),
                ),
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12)),
                  child: const Icon(Icons.location_on, color: AppColors.primary, size: 22),
                ),
              ),
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () => launchUrl(Uri.parse('tel:03001234567')),
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12)),
                  child: const Icon(Icons.call, color: AppColors.success, size: 22),
                ),
              ),
            ]),
          ]),
        ),
        const SizedBox(height: 16),

        // Price summary
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.divider)),
          child: Column(children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Text('Service', style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
              Flexible(
                child: Text(serviceName,
                    textAlign: TextAlign.end,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              ),
            ]),
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Text('Total Paid', style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
              Text('PKR ${totalAmount.toStringAsFixed(0)}',
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.primary)),
            ]),
          ]),
        ),
        const SizedBox(height: 20),

        // Track button
        ElevatedButton.icon(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  LiveTrackingScreen(provider: provider, estimatedMinutes: 30),
            ),
          ),
          icon: const Icon(Icons.map_outlined, size: 20),
          label: const Text('Track Provider Live'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            minimumSize: const Size(double.infinity, 52),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

// ─── Helpers ──────────────────────────────────────────────────────────────────

class _PriceRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;
  final Color? color;

  const _PriceRow(this.label, this.value, {this.bold = false, this.color});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(label,
              style: TextStyle(
                  fontSize: 13,
                  color: bold ? AppColors.textPrimary : AppColors.textSecondary,
                  fontWeight: bold ? FontWeight.w700 : FontWeight.normal)),
          Text(value,
              style: TextStyle(
                  fontSize: bold ? 15 : 13,
                  fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                  color: color ?? (bold ? AppColors.primary : AppColors.textPrimary))),
        ]),
      );
}
