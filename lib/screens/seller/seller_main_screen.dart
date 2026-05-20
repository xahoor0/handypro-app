import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../models/models.dart';
import '../../providers/app_provider.dart';
import '../../theme/app_theme.dart';

class SellerMainScreen extends StatefulWidget {
  const SellerMainScreen({super.key});

  @override
  State<SellerMainScreen> createState() => _SellerMainScreenState();
}

class _SellerMainScreenState extends State<SellerMainScreen> {
  int _currentIndex = 0;

  final _pages = const [
    _DashboardTab(),
    _OrdersTab(),
    _EarningsTab(),
    _SellerProfileTab(),
  ];

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: IndexedStack(index: _currentIndex, children: _pages),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: (i) => setState(() => _currentIndex = i),
          backgroundColor: AppColors.surface,
          destinations: const [
            NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Dashboard'),
            NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long), label: 'Orders'),
            NavigationDestination(icon: Icon(Icons.account_balance_wallet_outlined), selectedIcon: Icon(Icons.account_balance_wallet), label: 'Earnings'),
            NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
          ],
        ),
      ),
    );
  }
}

class _DashboardTab extends StatelessWidget {
  const _DashboardTab();

  void _showNotifications(BuildContext context, AppProvider provider) {
    final pendingCount = provider.bookings.where((b) => b.status == BookingStatus.pending).length;
    final completedCount = provider.bookings.where((b) => b.status == BookingStatus.completed).length;

    final notifications = [
      if (pendingCount > 0)
        (Icons.inbox_outlined, AppColors.primary, 'New Order Request', 'You have $pendingCount new booking request${pendingCount > 1 ? 's' : ''} waiting.', '2 min ago'),
      if (completedCount > 0)
        (Icons.star_outline, AppColors.star, 'Job Completed', 'Payment released for $completedCount completed job${completedCount > 1 ? 's' : ''}.', '1 hr ago'),
      (Icons.trending_up, AppColors.success, 'Profile Boost', 'Your profile views increased 24% this week!', '3 hrs ago'),
      (Icons.campaign_outlined, AppColors.secondary, 'Tip', 'Respond within 30 min to boost your ranking by 40%.', 'Yesterday'),
      (Icons.payment_outlined, AppColors.success, 'Payout Processed', 'PKR 4,500 has been sent to your bank account.', '2 days ago'),
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.55,
        builder: (_, ctrl) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Row(children: [
                const Text('Notifications', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                const Spacer(),
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('Mark all read')),
              ]),
            ),
            const Divider(height: 1),
            Expanded(
              child: notifications.isEmpty
                  ? const Center(child: Text('No notifications yet', style: TextStyle(color: Color(0xFF6B7280))))
                  : ListView.separated(
                      controller: ctrl,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: notifications.length,
                      separatorBuilder: (_, __) => const Divider(height: 1, indent: 68),
                      itemBuilder: (_, i) {
                        final n = notifications[i];
                        return ListTile(
                          leading: Container(
                            width: 42, height: 42,
                            decoration: BoxDecoration(color: n.$2.withValues(alpha: 0.12), shape: BoxShape.circle),
                            child: Icon(n.$1, color: n.$2, size: 20),
                          ),
                          title: Text(n.$3, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                          subtitle: Text(n.$4, style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
                          trailing: Text(n.$5, style: const TextStyle(fontSize: 10, color: Color(0xFF9CA3AF))),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    return Scaffold(
      backgroundColor: AppColors.background,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            backgroundColor: AppColors.primary,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('HandyPro Business', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
                Text('Welcome back, ${provider.userName.split(' ').first}', style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12)),
              ],
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.notifications_outlined, color: Colors.white),
                onPressed: () => _showNotifications(context, provider),
              ),
              const SizedBox(width: 4),
            ],
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _EarningsCard(),
                  const SizedBox(height: 16),
                  const Text('Quick Stats', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  _StatsGrid(),
                  const SizedBox(height: 20),
                  const Text('Recent Orders', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  if (provider.bookings.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Center(child: Text('No orders yet', style: TextStyle(color: AppColors.textSecondary))),
                    )
                  else
                    ...provider.bookings.take(3).map((b) => _OrderCard(booking: b, isSeller: true)),
                  const SizedBox(height: 20),
                  const Text('Profile Completion', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  _ProfileCompletion(),
                  const SizedBox(height: 20),
                  _ProTipCard(),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EarningsCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final now = DateTime.now();
    final thisMonthBookings = provider.bookings.where((b) => b.status == BookingStatus.completed && b.scheduledDate.month == now.month && b.scheduledDate.year == now.year);
    final thisMonthEarnings = thisMonthBookings.fold<double>(0, (sum, b) => sum + b.totalAmount);

    final pendingBookings = provider.bookings.where((b) => b.status == BookingStatus.pending || b.status == BookingStatus.confirmed || b.status == BookingStatus.inProgress);
    final pendingEarnings = pendingBookings.fold<double>(0, (sum, b) => sum + b.totalAmount);
    final totalRealOrders = provider.bookings.length;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF1A56DB), Color(0xFF0D3B99)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('This Month\'s Earnings', style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 13)),
          const SizedBox(height: 6),
          Text('PKR ${thisMonthEarnings.toStringAsFixed(0)}', style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Row(
            children: [
              const Icon(Icons.trending_up, color: Color(0xFF4ADE80), size: 16),
              const SizedBox(width: 4),
              Text('Real-time database sync', style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12)),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(child: _EarningsChip('Orders', '$totalRealOrders', Icons.receipt_long_outlined)),
              const SizedBox(width: 8),
              Expanded(child: _EarningsChip('Pending', 'PKR ${pendingEarnings.toStringAsFixed(0)}', Icons.hourglass_empty)),
              const SizedBox(width: 8),
              Expanded(child: _EarningsChip('Rating', '4.8 ⭐', Icons.star_outlined)),
            ],
          ),
        ],
      ),
    );
  }
}

class _EarningsChip extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _EarningsChip(this.label, this.value, this.icon);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10)),
      child: Column(
        children: [
          Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12), textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 9)),
        ],
      ),
    );
  }
}

class _StatsGrid extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final newRequests = provider.bookings.where((b) => b.status == BookingStatus.pending).length;
    final activeJobs = provider.bookings.where((b) => b.status == BookingStatus.confirmed || b.status == BookingStatus.inProgress).length;
    final completedJobs = provider.bookings.where((b) => b.status == BookingStatus.completed).length;

    final stats = [
      ('New Requests', '$newRequests', Icons.inbox_outlined, const Color(0xFF8B5CF6)),
      ('Active Jobs', '$activeJobs', Icons.build_outlined, const Color(0xFF3B82F6)),
      ('Completed', '$completedJobs', Icons.check_circle_outline, const Color(0xFF10B981)),
      ('Response Rate', '100%', Icons.speed_outlined, const Color(0xFFF59E0B)),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        childAspectRatio: 1.7,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
      ),
      itemCount: stats.length,
      itemBuilder: (_, i) {
        final s = stats[i];
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.divider, width: 0.5),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: s.$4.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                child: Icon(s.$3, color: s.$4, size: 20),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(s.$2, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: s.$4), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(s.$1, style: const TextStyle(fontSize: 9, color: AppColors.textSecondary), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ProfileCompletion extends StatelessWidget {
  void _showIdVerification(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: EdgeInsets.only(left: 20, right: 20, top: 20, bottom: MediaQuery.of(context).viewInsets.bottom + 32),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('ID Verification', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          const Text('Upload a clear photo of your CNIC (front & back) to get verified.', style: TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.5)),
          const SizedBox(height: 20),
          Row(children: [
            Expanded(child: _IdUploadBox(label: 'CNIC Front')),
            const SizedBox(width: 12),
            Expanded(child: _IdUploadBox(label: 'CNIC Back')),
          ]),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ID submitted for verification. Approval takes 1–2 business days.'), backgroundColor: AppColors.success));
            },
            style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
            child: const Text('Submit for Verification'),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = [
      ('Profile Photo', true, null),
      ('Bio & Skills', true, null),
      ('Service Packages', true, null),
      ('ID Verification', false, () => _showIdVerification(context)),
      ('Portfolio Images', false, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const _SellerReviewsScreen()))),
    ];
    final done = items.where((i) => i.$2).length;
    final pct = done / items.length;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.divider, width: 0.5)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('${(pct * 100).toInt()}% Complete', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              Text('$done/${items.length} done', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(value: pct, minHeight: 8, backgroundColor: AppColors.divider, valueColor: const AlwaysStoppedAnimation(AppColors.primary)),
          ),
          const SizedBox(height: 14),
          ...items.map((item) => GestureDetector(
            onTap: item.$3,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Icon(item.$2 ? Icons.check_circle : Icons.radio_button_unchecked, size: 18, color: item.$2 ? AppColors.success : AppColors.textLight),
                  const SizedBox(width: 8),
                  Text(item.$1, style: TextStyle(fontSize: 13, color: item.$2 ? AppColors.textPrimary : AppColors.textSecondary)),
                  if (!item.$2) ...[
                    const Spacer(),
                    const Text('Complete →', style: TextStyle(fontSize: 11, color: AppColors.primary, fontWeight: FontWeight.w600)),
                  ],
                ],
              ),
            ),
          )),
        ],
      ),
    );
  }
}

class _ProTipCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: Row(
        children: [
          Container(width: 40, height: 40, decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.lightbulb_outline, color: Colors.white, size: 22)),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Pro Tip 💡', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.primary)),
                SizedBox(height: 2),
                Text('Respond to requests within 1 hour to increase your ranking by 40%!', style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OrdersTab extends StatelessWidget {
  const _OrdersTab();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final bookings = provider.bookings;
    final pendingCount = bookings.where((b) => b.status == BookingStatus.pending).length;
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Orders'),
          bottom: TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'New ($pendingCount)'),
              const Tab(text: 'Active'),
              const Tab(text: 'Completed'),
              const Tab(text: 'Cancelled'),
            ],
            labelColor: AppColors.primary,
            unselectedLabelColor: AppColors.textSecondary,
            indicatorColor: AppColors.primary,
            tabAlignment: TabAlignment.start,
          ),
        ),
        body: TabBarView(
          children: [
            _NewRequestsList(bookings: bookings.where((b) => b.status == BookingStatus.pending).toList()),
            _SellerOrderList(bookings: bookings.where((b) => b.status == BookingStatus.inProgress || b.status == BookingStatus.confirmed).toList()),
            _SellerOrderList(bookings: bookings.where((b) => b.status == BookingStatus.completed).toList()),
            _SellerOrderList(bookings: bookings.where((b) => b.status == BookingStatus.cancelled).toList()),
          ],
        ),
      ),
    );
  }
}

class _NewRequestsList extends StatelessWidget {
  final List<Booking> bookings;
  const _NewRequestsList({required this.bookings});

  @override
  Widget build(BuildContext context) {
    if (bookings.isEmpty) {
      return const Center(child: Text('No new requests', style: TextStyle(color: AppColors.textSecondary)));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: bookings.length,
      itemBuilder: (_, i) {
        final b = bookings[i];
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.divider, width: 0.5)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: AppColors.secondary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(6)), child: Text(b.serviceName, style: const TextStyle(fontSize: 11, color: AppColors.secondary, fontWeight: FontWeight.w600))),
                  const Spacer(),
                  const Text('New', style: TextStyle(fontSize: 11, color: AppColors.primary, fontWeight: FontWeight.bold)),
                ],
              ),
              const SizedBox(height: 8),
              Text(b.description.isNotEmpty ? b.description : 'Service request: ${b.serviceName}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(Icons.person_outline, size: 13, color: AppColors.textLight),
                  const SizedBox(width: 4),
                  Text(b.providerName, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  const Spacer(),
                  const Icon(Icons.calendar_today_outlined, size: 13, color: AppColors.textLight),
                  const SizedBox(width: 4),
                  Text('${b.scheduledDate.day}/${b.scheduledDate.month}/${b.scheduledDate.year}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                ],
              ),
              const Divider(height: 16),
              Row(
                children: [
                  Text('PKR ${b.totalAmount.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: AppColors.primary)),
                  const Spacer(),
                  OutlinedButton(
                    onPressed: () {
                      context.read<AppProvider>().updateBookingStatus(b.id, BookingStatus.cancelled);
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Order declined'), backgroundColor: AppColors.error));
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      side: const BorderSide(color: AppColors.error),
                      minimumSize: const Size(80, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Text('Decline', style: TextStyle(fontSize: 12)),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: () {
                      context.read<AppProvider>().updateBookingStatus(b.id, BookingStatus.inProgress);
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Order accepted!'), backgroundColor: AppColors.success));
                    },
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(80, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Text('Accept', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SellerOrderList extends StatelessWidget {
  final List<Booking> bookings;
  const _SellerOrderList({required this.bookings});

  @override
  Widget build(BuildContext context) {
    if (bookings.isEmpty) {
      return const Center(child: Text('No orders here', style: TextStyle(color: AppColors.textSecondary)));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: bookings.length,
      itemBuilder: (_, i) => _OrderCard(booking: bookings[i], isSeller: true),
    );
  }
}

class _OrderCard extends StatelessWidget {
  final Booking booking;
  final bool isSeller;

  const _OrderCard({required this.booking, this.isSeller = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.divider, width: 0.5)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(booking.serviceName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14), overflow: TextOverflow.ellipsis)),
          Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: booking.status.color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(6)), child: Text(booking.status.label, style: TextStyle(fontSize: 11, color: booking.status.color, fontWeight: FontWeight.w600))),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          const Icon(Icons.calendar_today_outlined, size: 13, color: AppColors.textLight),
          const SizedBox(width: 4),
          Text('${booking.scheduledDate.day}/${booking.scheduledDate.month}/${booking.scheduledDate.year}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          const Spacer(),
          Text('${booking.currency} ${booking.totalAmount.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primary, fontSize: 14)),
        ]),
      ]),
    );
  }
}

class _EarningsTab extends StatelessWidget {
  const _EarningsTab();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final completedBookings = provider.bookings.where((b) => b.status == BookingStatus.completed);
    final totalEarnings = completedBookings.fold<double>(0, (sum, b) => sum + b.totalAmount);

    final now = DateTime.now();
    final thisMonthBookings = provider.bookings.where((b) => b.status == BookingStatus.completed && b.scheduledDate.month == now.month && b.scheduledDate.year == now.year);
    final thisMonthEarnings = thisMonthBookings.fold<double>(0, (sum, b) => sum + b.totalAmount);

    final lastMonthBookings = provider.bookings.where((b) => b.status == BookingStatus.completed && b.scheduledDate.month == (now.month == 1 ? 12 : now.month - 1) && b.scheduledDate.year == (now.month == 1 ? now.year - 1 : now.year));
    final lastMonthEarnings = lastMonthBookings.fold<double>(0, (sum, b) => sum + b.totalAmount);

    final pendingBookings = provider.bookings.where((b) => b.status == BookingStatus.pending || b.status == BookingStatus.confirmed || b.status == BookingStatus.inProgress);
    final pendingEarnings = pendingBookings.fold<double>(0, (sum, b) => sum + b.totalAmount);

    return Scaffold(
      appBar: AppBar(title: const Text('Earnings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF1A56DB), Color(0xFF0D3B99)]),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Total Earnings (Calculated)', style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 13)),
                const SizedBox(height: 6),
                Text('PKR ${totalEarnings.toStringAsFixed(0)}', style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800)),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _EarningsStat('This Month', 'PKR ${thisMonthEarnings.toStringAsFixed(0)}'),
                    _EarningsStat('Last Month', 'PKR ${lastMonthEarnings.toStringAsFixed(0)}'),
                    _EarningsStat('Pending', 'PKR ${pendingEarnings.toStringAsFixed(0)}'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Text('Monthly Trend', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          Container(
            height: 200,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.divider, width: 0.5)),
            child: BarChart(
              BarChartData(
                barTouchData: BarTouchData(enabled: false),
                titlesData: FlTitlesData(
                  bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, getTitlesWidget: (v, _) {
                    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun'];
                    if (v.toInt() < months.length) return Text(months[v.toInt()], style: const TextStyle(fontSize: 10, color: AppColors.textLight));
                    return const Text('');
                  })),
                  leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                barGroups: [
                  thisMonthEarnings / 2,
                  thisMonthEarnings / 1.5,
                  lastMonthEarnings,
                  thisMonthEarnings,
                  thisMonthEarnings * 1.2,
                  thisMonthEarnings + pendingEarnings
                ].asMap().entries.map((e) =>
                  BarChartGroupData(x: e.key, barRods: [BarChartRodData(toY: (e.value > 0 ? e.value : 1000) / 1000, color: AppColors.primary, width: 20, borderRadius: BorderRadius.circular(6))])
                ).toList(),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text('Recent Transactions', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          if (provider.bookings.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: Text('No transactions yet', style: TextStyle(color: AppColors.textSecondary))),
            )
          else
            ...provider.bookings.map((b) => Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.divider, width: 0.5)),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: b.status == BookingStatus.completed ? AppColors.success.withValues(alpha: 0.1) : AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(b.status == BookingStatus.completed ? Icons.arrow_downward : Icons.hourglass_empty, color: b.status == BookingStatus.completed ? AppColors.success : AppColors.primary, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${b.serviceName} - ${b.providerName}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                      Text('${b.scheduledDate.day}/${b.scheduledDate.month}/${b.scheduledDate.year} · ${b.status.label}', style: const TextStyle(fontSize: 11, color: AppColors.textLight)),
                    ]),
                  ),
                  Text(
                    'PKR ${b.totalAmount.toStringAsFixed(0)}',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: b.status == BookingStatus.completed ? AppColors.success : AppColors.primary),
                  ),
                ],
              ),
            )),
        ],
      ),
    );
  }
}

class _EarningsStat extends StatelessWidget {
  final String label;
  final String value;
  const _EarningsStat(this.label, this.value);

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 11)),
    Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
  ]);
}

class _SellerProfileTab extends StatefulWidget {
  const _SellerProfileTab();

  @override
  State<_SellerProfileTab> createState() => _SellerProfileTabState();
}

class _SellerProfileTabState extends State<_SellerProfileTab> {
  String? _profileImagePath;

  Future<void> _pickProfilePhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Profile Photo', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            const SizedBox(height: 8),
            ListTile(leading: const Icon(Icons.camera_alt_outlined), title: const Text('Camera'), onTap: () => Navigator.pop(context, ImageSource.camera)),
            ListTile(leading: const Icon(Icons.photo_library_outlined), title: const Text('Gallery'), onTap: () => Navigator.pop(context, ImageSource.gallery)),
          ]),
        ),
      ),
    );
    if (source == null) return;
    final file = await ImagePicker().pickImage(source: source, imageQuality: 80, maxWidth: 800);
    if (file != null && mounted) setState(() => _profileImagePath = file.path);
  }

  void _editProfile(BuildContext context, AppProvider provider) {
    final nameCtrl = TextEditingController(text: provider.userName);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Edit Profile'),
        content: TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full Name', prefixIcon: Icon(Icons.person_outline))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(onPressed: () { provider.updateUserName(nameCtrl.text.trim()); Navigator.pop(ctx); }, child: const Text('Save')),
        ],
      ),
    );
  }

  void _manageServices(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => StatefulBuilder(
        builder: (ctx, setS) {
          // Local services list with mutable state inside sheet
          final services = <(String, String, String)>[
            ('Basic Plumbing Fix', 'PKR 1,500', '1–2 hrs'),
            ('Pipe Replacement', 'PKR 3,500', '3–4 hrs'),
            ('Full Bathroom Fitting', 'PKR 12,000', '1–2 days'),
          ];

          void showServiceDialog({int? editIndex}) {
            final nameCtrl = TextEditingController(text: editIndex != null ? services[editIndex].$1 : '');
            final priceCtrl = TextEditingController(text: editIndex != null ? services[editIndex].$2 : 'PKR ');
            final durCtrl = TextEditingController(text: editIndex != null ? services[editIndex].$3 : '');
            showDialog(
              context: ctx,
              builder: (dCtx) => AlertDialog(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                title: Text(editIndex != null ? 'Edit Service' : 'Add Service'),
                content: Column(mainAxisSize: MainAxisSize.min, children: [
                  TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Service Name', prefixIcon: Icon(Icons.home_repair_service_outlined))),
                  const SizedBox(height: 10),
                  TextField(controller: priceCtrl, decoration: const InputDecoration(labelText: 'Price (e.g. PKR 1,500)', prefixIcon: Icon(Icons.attach_money))),
                  const SizedBox(height: 10),
                  TextField(controller: durCtrl, decoration: const InputDecoration(labelText: 'Duration (e.g. 1–2 hrs)', prefixIcon: Icon(Icons.timer_outlined))),
                ]),
                actions: [
                  if (editIndex != null)
                    TextButton(
                      onPressed: () { setS(() => services.removeAt(editIndex)); Navigator.pop(dCtx); },
                      child: const Text('Delete', style: TextStyle(color: AppColors.error)),
                    ),
                  TextButton(onPressed: () => Navigator.pop(dCtx), child: const Text('Cancel')),
                  ElevatedButton(
                    onPressed: () {
                      if (nameCtrl.text.trim().isEmpty) return;
                      final entry = (nameCtrl.text.trim(), priceCtrl.text.trim(), durCtrl.text.trim());
                      setS(() {
                        if (editIndex != null) {
                          services[editIndex] = entry;
                        } else {
                          services.add(entry);
                        }
                      });
                      Navigator.pop(dCtx);
                    },
                    child: const Text('Save'),
                  ),
                ],
              ),
            );
          }

          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.6,
            builder: (_, ctrl) => ListView(
              controller: ctrl,
              padding: const EdgeInsets.all(20),
              children: [
                const Text('My Services', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 16),
                ...services.asMap().entries.map((e) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.divider)),
                  child: Row(children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(e.value.$1, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                      Text('${e.value.$2} · ${e.value.$3}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    ])),
                    IconButton(icon: const Icon(Icons.edit_outlined, size: 18, color: AppColors.primary), onPressed: () => showServiceDialog(editIndex: e.key)),
                  ]),
                )),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  onPressed: () => showServiceDialog(),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add Service'),
                  style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _availability(BuildContext context) {
    final days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    final available = [true, true, true, true, true, true, false];
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => StatefulBuilder(builder: (ctx, setState) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('My Availability', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          const Text('Working hours: 9:00 AM – 6:00 PM', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
          const SizedBox(height: 16),
          ...List.generate(days.length, (i) => SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(days[i], style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
            value: available[i],
            activeColor: AppColors.primary,
            onChanged: (v) => setState(() => available[i] = v),
          )),
          const SizedBox(height: 8),
          ElevatedButton(onPressed: () => Navigator.pop(ctx), style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), child: const Text('Save')),
        ]),
      )),
    );
  }

  void _bankDetails(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: EdgeInsets.only(left: 20, right: 20, top: 20, bottom: MediaQuery.of(context).viewInsets.bottom + 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Bank Details', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          const TextField(decoration: InputDecoration(labelText: 'Bank Name', prefixIcon: Icon(Icons.account_balance_outlined))),
          const SizedBox(height: 12),
          const TextField(decoration: InputDecoration(labelText: 'Account Title', prefixIcon: Icon(Icons.person_outline))),
          const SizedBox(height: 12),
          const TextField(keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'Account Number', prefixIcon: Icon(Icons.numbers_outlined))),
          const SizedBox(height: 12),
          const TextField(decoration: InputDecoration(labelText: 'IBAN (optional)', prefixIcon: Icon(Icons.credit_card_outlined))),
          const SizedBox(height: 20),
          ElevatedButton(onPressed: () => Navigator.pop(context), style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), child: const Text('Save Bank Details')),
        ]),
      ),
    );
  }

  void _showHelp(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        builder: (_, ctrl) => ListView(
          controller: ctrl,
          padding: const EdgeInsets.all(20),
          children: [
            const Text('Help & Support', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            ...[
              ('How do I receive orders?', 'Customers book you directly. You\'ll get a notification and can accept or decline within 30 minutes.'),
              ('How do I get paid?', 'Payment is released after job completion. Funds reach your bank within 1–2 business days.'),
              ('What if a customer cancels?', 'If cancelled less than 2 hours before, you receive 50% compensation automatically.'),
              ('How to improve my ranking?', 'Complete jobs on time, maintain 4.5+ rating, and respond to messages quickly.'),
              ('Contact support', 'Email: sellers@handypro.pk\nWhatsApp: 0311-HANDYPRO'),
            ].map((faq) => ExpansionTile(
              title: Text(faq.$1, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              children: [Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: Text(faq.$2, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.5)))],
            )),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    return Scaffold(
      backgroundColor: AppColors.background,
      body: ListView(
        children: [
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.fromLTRB(20, 50, 20, 20),
            child: Column(children: [
              Stack(children: [
                CircleAvatar(
                  radius: 44,
                  backgroundColor: AppColors.primary,
                  backgroundImage: _profileImagePath != null ? FileImage(File(_profileImagePath!)) : null,
                  child: _profileImagePath == null ? const Icon(Icons.person, color: Colors.white, size: 48) : null,
                ),
                Positioned(bottom: 0, right: 0, child: GestureDetector(
                  onTap: _pickProfilePhoto,
                  child: Container(width: 28, height: 28, decoration: const BoxDecoration(color: AppColors.secondary, shape: BoxShape.circle), child: const Icon(Icons.camera_alt, color: Colors.white, size: 14)),
                )),
              ]),
              const SizedBox(height: 12),
              Text(provider.userName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const Text('Home Services Expert', style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
              const SizedBox(height: 6),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.star, color: AppColors.star, size: 16),
                const SizedBox(width: 4),
                const Text('4.8 rating', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(width: 12),
                const Icon(Icons.verified, color: AppColors.verified, size: 16),
                const SizedBox(width: 4),
                const Text('Verified', style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.verified)),
              ]),
              const SizedBox(height: 16),
              Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: const [
                _SellerStat('Total Jobs', '89'),
                _SellerStat('This Month', '12'),
                _SellerStat('Rating', '4.8'),
              ]),
            ]),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(children: [
              _SellerMenuTile(Icons.person_outline, 'Edit Profile', () => _editProfile(context, provider)),
              _SellerMenuTile(Icons.home_repair_service_outlined, 'Manage Services', () => _manageServices(context)),
              _SellerMenuTile(Icons.photo_library_outlined, 'Portfolio', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const _SellerReviewsScreen()))),
              _SellerMenuTile(Icons.schedule_outlined, 'Availability', () => _availability(context)),
              _SellerMenuTile(Icons.payment_outlined, 'Bank Details', () => _bankDetails(context)),
              _SellerMenuTile(Icons.reviews_outlined, 'My Reviews', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const _SellerReviewsScreen()))),
              _SellerMenuTile(Icons.help_outline, 'Help & Support', () => _showHelp(context)),
              const SizedBox(height: 12),
              // ── Dark Mode & Mode Switch ─────────────────────────
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.divider, width: 0.5),
                ),
                child: Column(children: [
                  SwitchListTile(
                    secondary: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: provider.isDarkMode
                            ? const Color(0xFF1E2130)
                            : AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        provider.isDarkMode ? Icons.dark_mode : Icons.light_mode,
                        color: provider.isDarkMode
                            ? const Color(0xFF60A5FA)
                            : AppColors.primary,
                        size: 20,
                      ),
                    ),
                    title: const Text('Dark Mode',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                    value: provider.isDarkMode,
                    activeColor: AppColors.primary,
                    onChanged: (_) => provider.toggleDarkMode(),
                  ),
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  ListTile(
                    leading: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.swap_horiz_rounded,
                          color: AppColors.primary, size: 20),
                    ),
                    title: const Text('Switch to Buyer Mode',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                    subtitle: const Text('Book home services',
                        style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                    trailing: const Icon(Icons.arrow_forward_ios,
                        size: 14, color: AppColors.textLight),
                    onTap: () {
                      provider.setRole(UserRole.buyer);
                      Navigator.pushReplacementNamed(context, '/buyer-home');
                    },
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () { provider.logout(); Navigator.pushReplacementNamed(context, '/role-selection'); },
                style: OutlinedButton.styleFrom(foregroundColor: AppColors.error, side: const BorderSide(color: AppColors.error), minimumSize: const Size(double.infinity, 50), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                child: const Text('Sign Out'),
              ),
              const SizedBox(height: 24),
            ]),
          ),
        ],
      ),
    );
  }
}

class _SellerReviewsScreen extends StatelessWidget {
  const _SellerReviewsScreen();

  static const _reviews = [
    ('Ali Hassan', 'AH', Color(0xFF6366F1), 5.0, 'Excellent work! Fixed the pipe quickly and cleaned up after. Very professional.', '2 days ago'),
    ('Sara Khan', 'SK', Color(0xFF10B981), 4.0, 'Good service, arrived on time. Price was fair.', '1 week ago'),
    ('Bilal Ahmed', 'BA', Color(0xFFF59E0B), 5.0, 'Best plumber in Lahore! Highly recommended.', '2 weeks ago'),
    ('Nadia Malik', 'NM', Color(0xFFEF4444), 4.0, 'Resolved the issue but took longer than expected.', '1 month ago'),
  ];

  @override
  Widget build(BuildContext context) {
    final avg = _reviews.fold(0.0, (s, r) => s + r.$4) / _reviews.length;
    return Scaffold(
      appBar: AppBar(title: const Text('My Reviews')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(gradient: const LinearGradient(colors: [AppColors.primary, AppColors.primaryDark]), borderRadius: BorderRadius.circular(16)),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              Column(children: [
                Text(avg.toStringAsFixed(1), style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w800)),
                const Text('Average Rating', style: TextStyle(color: Colors.white70, fontSize: 12)),
              ]),
              Column(children: [
                Text('${_reviews.length}', style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w800)),
                const Text('Total Reviews', style: TextStyle(color: Colors.white70, fontSize: 12)),
              ]),
            ]),
          ),
          ..._reviews.map((r) => Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.divider, width: 0.5)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                CircleAvatar(radius: 18, backgroundColor: r.$3, child: Text(r.$2, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700))),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(r.$1, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  Text(r.$6, style: const TextStyle(fontSize: 11, color: AppColors.textLight)),
                ])),
                Row(children: List.generate(5, (i) => Icon(Icons.star, size: 14, color: i < r.$4 ? AppColors.star : AppColors.divider))),
              ]),
              const SizedBox(height: 8),
              Text(r.$5, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4)),
            ]),
          )),
        ],
      ),
    );
  }
}

class _SellerStat extends StatelessWidget {
  final String label;
  final String value;
  const _SellerStat(this.label, this.value);

  @override
  Widget build(BuildContext context) => Column(children: [
    Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.primary)),
    Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
  ]);
}

class _SellerMenuTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  const _SellerMenuTile(this.icon, this.title, this.onTap);

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.divider, width: 0.5)),
    child: ListTile(
      leading: Icon(icon, color: AppColors.primary, size: 22),
      title: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
      trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: AppColors.textLight),
      onTap: onTap,
    ),
  );
}

class _IdUploadBox extends StatefulWidget {
  final String label;
  const _IdUploadBox({required this.label});

  @override
  State<_IdUploadBox> createState() => _IdUploadBoxState();
}

class _IdUploadBoxState extends State<_IdUploadBox> {
  String? _imagePath;

  Future<void> _pick() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (file != null && mounted) setState(() => _imagePath = file.path);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _pick,
      child: Container(
        height: 110,
        decoration: BoxDecoration(
          color: _imagePath != null ? AppColors.success.withValues(alpha: 0.05) : AppColors.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _imagePath != null ? AppColors.success : AppColors.divider, width: _imagePath != null ? 2 : 1),
        ),
        child: _imagePath != null
            ? ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: Stack(fit: StackFit.expand, children: [
                  Image.file(File(_imagePath!), fit: BoxFit.cover),
                  Positioned(bottom: 4, left: 0, right: 0, child: Center(child: Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: AppColors.success, borderRadius: BorderRadius.circular(8)), child: Text(widget.label, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600))))),
                ]),
              )
            : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.add_photo_alternate_outlined, color: AppColors.textLight, size: 28),
                const SizedBox(height: 6),
                Text(widget.label, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w500)),
                const Text('Tap to upload', style: TextStyle(fontSize: 10, color: AppColors.textLight)),
              ]),
      ),
    );
  }
}
