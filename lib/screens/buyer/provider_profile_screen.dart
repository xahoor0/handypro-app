import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../providers/app_provider.dart';
import '../../theme/app_theme.dart';
import 'booking_screen.dart';
import 'chat_screen.dart';

class ProviderProfileScreen extends StatelessWidget {
  final ServiceProvider provider;
  const ProviderProfileScreen({super.key, required this.provider});

  @override
  Widget build(BuildContext context) {
    final appProvider = context.watch<AppProvider>();
    final isFav = appProvider.isFavorite(provider.id);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 220,
            pinned: true,
            backgroundColor: AppColors.surface,
            actions: [
              IconButton(
                icon: Icon(isFav ? Icons.favorite : Icons.favorite_border, color: isFav ? AppColors.error : AppColors.textPrimary),
                onPressed: () => appProvider.toggleFavorite(provider),
              ),
              IconButton(icon: const Icon(Icons.share_outlined), onPressed: () {}),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [provider.avatarColor, provider.avatarColor.withValues(alpha: 0.7)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: SafeArea(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(height: 40),
                      Stack(
                        children: [
                          CircleAvatar(
                            radius: 44,
                            backgroundColor: Colors.white.withValues(alpha: 0.3),
                            child: Text(
                              provider.initials,
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 28),
                            ),
                          ),
                          Positioned(
                            bottom: 2,
                            right: 2,
                            child: Container(
                              width: 18,
                              height: 18,
                              decoration: BoxDecoration(
                                color: provider.isOnline ? AppColors.online : AppColors.offline,
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white, width: 2.5),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            provider.name,
                            style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
                          ),
                          if (provider.isVerified) ...[
                            const SizedBox(width: 6),
                            const Icon(Icons.verified, color: Colors.white, size: 18),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        provider.categoryName,
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Column(
              children: [
                _StatsRow(provider: provider),
                const SizedBox(height: 12),
                _Section(
                  title: 'About',
                  child: Text(
                    provider.bio,
                    style: const TextStyle(color: AppColors.textSecondary, fontSize: 14, height: 1.6),
                  ),
                ),
                const SizedBox(height: 12),
                _Section(
                  title: 'Skills',
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: provider.skills.map((s) => Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: provider.avatarColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: provider.avatarColor.withValues(alpha: 0.3)),
                      ),
                      child: Text(s, style: TextStyle(fontSize: 12, color: provider.avatarColor, fontWeight: FontWeight.w500)),
                    )).toList(),
                  ),
                ),
                const SizedBox(height: 12),
                _PackagesSection(provider: provider),
                const SizedBox(height: 12),
                _ReviewsSection(provider: provider),
                const SizedBox(height: 100),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: _BottomBar(provider: provider),
    );
  }
}

class _StatsRow extends StatelessWidget {
  final ServiceProvider provider;
  const _StatsRow({required this.provider});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        children: [
          _StatCell(label: 'Rating', value: provider.rating.toString(), icon: Icons.star, color: AppColors.star),
          _divider(),
          _StatCell(label: 'Reviews', value: '${provider.reviewCount}', icon: Icons.chat_bubble_outline, color: AppColors.primary),
          _divider(),
          _StatCell(label: 'Jobs Done', value: '${provider.jobsCompleted}+', icon: Icons.check_circle_outline, color: AppColors.success),
          _divider(),
          _StatCell(label: 'Response', value: provider.responseTime, icon: Icons.timer_outlined, color: AppColors.secondary),
        ],
      ),
    );
  }

  Widget _divider() => Container(width: 1, height: 40, color: AppColors.divider);
}

class _StatCell extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCell({required this.label, required this.value, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 4),
          Text(value, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: color)),
          Text(label, style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final Widget child;

  const _Section({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _PackagesSection extends StatefulWidget {
  final ServiceProvider provider;
  const _PackagesSection({required this.provider});

  @override
  State<_PackagesSection> createState() => _PackagesSectionState();
}

class _PackagesSectionState extends State<_PackagesSection> with SingleTickerProviderStateMixin {
  late TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: widget.provider.packages.length, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pkgs = widget.provider.packages;
    final colors = [AppColors.success, AppColors.primary, AppColors.secondary];

    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Service Packages', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          TabBar(
            controller: _tab,
            tabs: pkgs.asMap().entries.map((e) => Tab(text: e.value.name)).toList(),
            labelColor: Colors.white,
            unselectedLabelColor: AppColors.textSecondary,
            indicator: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(8),
            ),
            dividerColor: Colors.transparent,
            splashFactory: NoSplash.splashFactory,
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 240,
            child: TabBarView(
              controller: _tab,
              children: pkgs.asMap().entries.map((e) {
                final pkg = e.value;
                final color = colors[e.key % colors.length];
                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: color.withValues(alpha: 0.2)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(pkg.description, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                          Text(
                            'PKR ${pkg.price.toStringAsFixed(0)}',
                            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color),
                          ),
                        ],
                      ),
                      Text(
                        '${pkg.deliveryDays} day${pkg.deliveryDays > 1 ? 's' : ''} service',
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 10),
                      ...pkg.features.map((f) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: [
                            Icon(Icons.check_circle, size: 15, color: color),
                            const SizedBox(width: 8),
                            Expanded(child: Text(f, style: const TextStyle(fontSize: 12, color: AppColors.textPrimary))),
                          ],
                        ),
                      )),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewsSection extends StatelessWidget {
  final ServiceProvider provider;
  const _ReviewsSection({required this.provider});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Reviews (${provider.reviewCount})',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              Row(
                children: [
                  const Icon(Icons.star, color: AppColors.star, size: 16),
                  const SizedBox(width: 2),
                  Text(
                    provider.rating.toString(),
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...provider.reviews.map((r) => _ReviewCard(review: r)),
        ],
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  final Review review;
  const _ReviewCard({required this.review});

  @override
  Widget build(BuildContext context) {
    final diff = DateTime.now().difference(review.date);
    final timeAgo = diff.inDays > 0 ? '${diff.inDays}d ago' : '${diff.inHours}h ago';

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: review.buyerAvatarColor,
                child: Text(review.buyerInitials, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(review.buyerName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                    Text(timeAgo, style: const TextStyle(fontSize: 11, color: AppColors.textLight)),
                  ],
                ),
              ),
              RatingBarIndicator(
                rating: review.rating,
                itemBuilder: (_, __) => const Icon(Icons.star, color: AppColors.star),
                itemSize: 14,
                itemCount: 5,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(review.comment, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.5)),
          const Divider(height: 20),
        ],
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  final ServiceProvider provider;
  const _BottomBar({required this.provider});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => ChatScreen(provider: provider)),
              ),
              icon: const Icon(Icons.chat_bubble_outline, size: 18),
              label: const Text('Message'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 50),
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: AppColors.primary),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: ElevatedButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => BookingScreen(provider: provider)),
              ),
              icon: const Icon(Icons.calendar_month_outlined, size: 18),
              label: Text('Book · ${provider.formattedRate}'),
              style: ElevatedButton.styleFrom(minimumSize: const Size(0, 50)),
            ),
          ),
        ],
      ),
    );
  }
}
