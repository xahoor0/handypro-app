import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../data/mock_data.dart';
import '../../models/models.dart';
import '../../providers/app_provider.dart';
import '../../services/supabase_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/provider_card.dart';
import 'ai_agent_screen.dart';
import 'before_after_proof_screen.dart';
import 'category_providers_screen.dart';
import 'emergency_sos_screen.dart';
import 'photo_diagnosis_screen.dart';
import 'provider_profile_screen.dart';
import 'live_tracking_screen.dart';
import 'subscription_screen.dart';

class BuyerMainScreen extends StatefulWidget {
  const BuyerMainScreen({super.key});

  @override
  State<BuyerMainScreen> createState() => _BuyerMainScreenState();
}

class _BuyerMainScreenState extends State<BuyerMainScreen> {
  int _currentIndex = 0;
  int _prevIndex = 0; // remember which tab to go back to from AI

  late final List<Widget> _pages;

  @override
  void initState() {
    super.initState();
    _pages = [
      _HomeTab(onSearchTap: () => setState(() => _currentIndex = 1)),
      const _SearchTab(),
      const _BookingsTab(),
      const _ChatsTab(),
      const _ProfileTab(),
      AiAgentScreen(onBack: () => setState(() => _currentIndex = _prevIndex)),
    ];
  }

  void _openAi() {
    setState(() {
      _prevIndex = _currentIndex;
      _currentIndex = 5;
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (_currentIndex == 5) {
          setState(() => _currentIndex = _prevIndex);
        }
        // On all other tabs: back button does nothing (stays on home)
      },
      child: Scaffold(
      body: IndexedStack(index: _currentIndex, children: _pages),
      floatingActionButton: _currentIndex == 5
          ? null
          : FloatingActionButton.extended(
              onPressed: _openAi,
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              elevation: 6,
              icon: const Icon(Icons.smart_toy_rounded),
              label: const Text('AI Agent', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: _currentIndex == 5 ? null : NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (i) => setState(() => _currentIndex = i),
        backgroundColor: AppColors.surface,
        elevation: 8,
        shadowColor: Colors.black12,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Home'),
          NavigationDestination(
              icon: Icon(Icons.search_outlined),
              selectedIcon: Icon(Icons.search),
              label: 'Search'),
          NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined),
              selectedIcon: Icon(Icons.receipt_long),
              label: 'Bookings'),
          NavigationDestination(
              icon: Icon(Icons.chat_bubble_outline),
              selectedIcon: Icon(Icons.chat_bubble),
              label: 'Chats'),
          NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Profile'),
        ],
      ),
      ),
    );
  }
}

class _HomeTab extends StatelessWidget {
  final VoidCallback? onSearchTap;
  const _HomeTab({this.onSearchTap});

  @override
  Widget build(BuildContext context) {
    final appProvider = context.watch<AppProvider>();
    final featured = appProvider.getFilteredProviders()
        .take(appProvider.hasLocation ? 8 : 6)
        .toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: _HomeHeader(
              appProvider: appProvider,
              onNotificationTap: () => _showNotifications(context),
              onLocationTap: () => _showLocationPicker(context, appProvider),
              onSearchTap: onSearchTap,
            ),
          ),
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 20),
                _PromoBanner(),
                const SizedBox(height: 24),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      const Text('Services', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                      const Spacer(),
                      GestureDetector(
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CategoryProvidersScreen())),
                        child: const Text('See all', style: TextStyle(fontSize: 13, color: AppColors.primary, fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: 106,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: MockData.categories.length,
                    itemBuilder: (ctx, i) {
                      final cat = MockData.categories[i];
                      return _CategoryChip(
                        category: cat,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) =>
                                  CategoryProvidersScreen(category: cat)),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 24),
                if (!appProvider.hasLocation)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: _LocationPromptCard(appProvider: appProvider),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Row(children: [
                    Text(
                      appProvider.hasLocation
                          ? 'Nearby Pros · ${appProvider.selectedCity?.name ?? appProvider.locationLabel.split(' •').first}'
                          : 'Top Rated Pros',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: AppColors.secondary.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(20)),
                      child: const Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.star_rounded, color: AppColors.secondary, size: 12),
                        SizedBox(width: 3),
                        Text('Verified', style: TextStyle(color: AppColors.secondary, fontSize: 10, fontWeight: FontWeight.w700)),
                      ]),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CategoryProvidersScreen())),
                      child: const Text('See all', style: TextStyle(fontSize: 13, color: AppColors.primary, fontWeight: FontWeight.w600)),
                    ),
                  ]),
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: featured
                        .map((p) => ProviderCard(
                              provider: p,
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) =>
                                        ProviderProfileScreen(provider: p)),
                              ),
                            ))
                        .toList(),
                  ),
                ),
                const SizedBox(height: 24),
                _UniqueFeatureSection(),
                const SizedBox(height: 24),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: Text('Browse by Category', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 4,
                      childAspectRatio: 0.85,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                    ),
                    itemCount: MockData.categories.length,
                    itemBuilder: (ctx, i) {
                      final cat = MockData.categories[i];
                      return _GridCategoryItem(
                        category: cat,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) =>
                                  CategoryProvidersScreen(category: cat)),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showLocationPicker(BuildContext context, AppProvider appProvider) {
    Navigator.push(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _MapLocationPicker(appProvider: appProvider),
      ),
    );
  }

  void _showNotifications(BuildContext context) {
    Navigator.push(context,
        MaterialPageRoute(builder: (_) => const _NotificationsScreen()));
  }
}

// ─── Home Header ─────────────────────────────────────────────────────────────

class _HomeHeader extends StatelessWidget {
  final AppProvider appProvider;
  final VoidCallback onNotificationTap;
  final VoidCallback onLocationTap;
  final VoidCallback? onSearchTap;

  const _HomeHeader({
    required this.appProvider,
    required this.onNotificationTap,
    required this.onLocationTap,
    this.onSearchTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF1E3A8A), Color(0xFF2563EB), Color(0xFF3B82F6)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: Stack(
        children: [
          // Decorative circles
          Positioned(
            top: -30,
            right: -20,
            child: Container(
              width: 160,
              height: 160,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.06),
              ),
            ),
          ),
          Positioned(
            top: 40,
            right: 60,
            child: Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.04),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top row: greeting + notification
                  Row(children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Good day, ${appProvider.userName.split(' ').first} 👋',
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 13, fontWeight: FontWeight.w500),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Find a Pro Today',
                            style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.5),
                          ),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: onNotificationTap,
                      child: Stack(children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(13),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
                          ),
                          child: const Icon(Icons.notifications_outlined, color: Colors.white, size: 22),
                        ),
                        Positioned(
                          top: 8,
                          right: 8,
                          child: Container(
                            width: 9,
                            height: 9,
                            decoration: const BoxDecoration(color: AppColors.secondary, shape: BoxShape.circle),
                          ),
                        ),
                      ]),
                    ),
                  ]).animate().fadeIn(duration: 400.ms).slideY(begin: -0.2, end: 0),

                  const SizedBox(height: 16),

                  // Location pill
                  GestureDetector(
                    onTap: onLocationTap,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Container(
                          width: 18,
                          height: 18,
                          decoration: const BoxDecoration(color: AppColors.secondary, shape: BoxShape.circle),
                          child: const Icon(Icons.location_on, color: Colors.white, size: 11),
                        ),
                        const SizedBox(width: 6),
                        Text(appProvider.locationLabel, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                        const SizedBox(width: 4),
                        const Icon(Icons.keyboard_arrow_down, color: Colors.white70, size: 16),
                      ]),
                    ),
                  ).animate(delay: 100.ms).fadeIn(duration: 400.ms),

                  const SizedBox(height: 20),

                  // Search bar
                  GestureDetector(
                    onTap: onSearchTap,
                    child: Container(
                      height: 50,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 16, offset: const Offset(0, 4))],
                      ),
                      child: Row(children: [
                        const SizedBox(width: 14),
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(8)),
                          child: const Icon(Icons.search_rounded, color: AppColors.primary, size: 16),
                        ),
                        const SizedBox(width: 10),
                        const Text('Search plumber, electrician, AC...', style: TextStyle(color: AppColors.textLight, fontSize: 13)),
                      ]),
                    ),
                  ).animate(delay: 200.ms).fadeIn(duration: 400.ms).slideY(begin: 0.2, end: 0),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Promo Banner ─────────────────────────────────────────────────────────────

class _PromoBanner extends StatefulWidget {
  @override
  State<_PromoBanner> createState() => _PromoBannerState();
}

class _PromoBannerState extends State<_PromoBanner> {
  final _controller = PageController();
  int _current = 0;

  final _banners = const [
    _BannerData('Get 20% off your first booking!', 'Use code: HANDY20',
        Color(0xFF8B5CF6), Icons.local_offer),
    _BannerData(
        'Emergency Services 24/7',
        'Plumbers & Electricians available now',
        Color(0xFFEF4444),
        Icons.emergency),
    _BannerData(
        'Verified Professionals Only',
        '500+ skilled experts in your city',
        Color(0xFF10B981),
        Icons.verified_user),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 130,
          child: PageView.builder(
            controller: _controller,
            onPageChanged: (i) => setState(() => _current = i),
            itemCount: _banners.length,
            itemBuilder: (ctx, i) {
              final b = _banners[i];
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [b.color, b.color.withValues(alpha: 0.8)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [BoxShadow(color: b.color.withValues(alpha: 0.3), blurRadius: 16, offset: const Offset(0, 6))],
                  ),
                  child: Stack(children: [
                    Positioned(
                      right: -15,
                      top: -15,
                      child: Container(
                        width: 100,
                        height: 100,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.08)),
                      ),
                    ),
                    Positioned(
                      right: 20,
                      bottom: -20,
                      child: Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.06)),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Row(children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(20)),
                                child: const Text('Limited Offer', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600)),
                              ),
                              const SizedBox(height: 6),
                              Text(b.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15, height: 1.2)),
                              const SizedBox(height: 3),
                              Text(b.subtitle, style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 11)),
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                                child: Text('Claim Now →', style: TextStyle(color: b.color, fontSize: 11, fontWeight: FontWeight.w700)),
                              ),
                            ],
                          ),
                        ),
                        Icon(b.icon, color: Colors.white.withValues(alpha: 0.25), size: 70),
                      ]),
                    ),
                  ]),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(
            _banners.length,
            (i) => AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: _current == i ? 24 : 6,
              height: 6,
              decoration: BoxDecoration(
                color: _current == i ? AppColors.primary : AppColors.divider,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _BannerData {
  final String title;
  final String subtitle;
  final Color color;
  final IconData icon;
  const _BannerData(this.title, this.subtitle, this.color, this.icon);
}

class _CategoryChip extends StatelessWidget {
  final CategoryModel category;
  final VoidCallback onTap;

  const _CategoryChip({required this.category, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 82,
        margin: const EdgeInsets.only(right: 10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          boxShadow: AppColors.softShadow,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [category.color.withValues(alpha: 0.15), category.color.withValues(alpha: 0.05)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(category.icon, color: category.color, size: 24),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                category.name,
                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GridCategoryItem extends StatelessWidget {
  final CategoryModel category;
  final VoidCallback onTap;

  const _GridCategoryItem({required this.category, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          boxShadow: AppColors.softShadow,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [category.color.withValues(alpha: 0.18), category.color.withValues(alpha: 0.06)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(category.icon, color: category.color, size: 24),
            ),
            const SizedBox(height: 7),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                category.name,
                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UniqueFeatureSection extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          child: Row(children: [
            Container(
              width: 4,
              height: 20,
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [AppColors.primary, AppColors.accent], begin: Alignment.topCenter, end: Alignment.bottomCenter),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 8),
            const Text('Smart Features', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(8)),
              child: const Text('NEW', style: TextStyle(color: AppColors.primary, fontSize: 10, fontWeight: FontWeight.w700)),
            ),
          ]),
        ),
        // SOS — full-width pulsing card
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: GestureDetector(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EmergencySOSScreen())),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFFDC2626), Color(0xFF991B1B)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [BoxShadow(color: const Color(0xFFDC2626).withValues(alpha: 0.4), blurRadius: 20, offset: const Offset(0, 6))],
              ),
              child: Row(children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(14)),
                  child: const Icon(Icons.emergency_rounded, color: Colors.white, size: 26),
                ),
                const SizedBox(width: 14),
                const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Emergency SOS', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
                  SizedBox(height: 2),
                  Text('Pro at your door in under 1 hour · 24/7', style: TextStyle(color: Colors.white70, fontSize: 11)),
                ])),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                  child: const Text('SOS', style: TextStyle(color: Color(0xFFDC2626), fontWeight: FontWeight.w900, fontSize: 14, letterSpacing: 1)),
                ),
              ]),
            ),
          ),
        ).animate().fadeIn(delay: 100.ms, duration: 400.ms).slideX(begin: -0.1, end: 0),

        const SizedBox(height: 10),

        // 2x2 grid of feature cards
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            Expanded(child: _FeatureCard(
              gradient: const LinearGradient(colors: [Color(0xFF2563EB), Color(0xFF7C3AED)], begin: Alignment.topLeft, end: Alignment.bottomRight),
              icon: Icons.document_scanner_rounded,
              title: 'AI Diagnosis',
              subtitle: 'Snap & diagnose instantly',
              tag: 'Powered by AI',
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PhotoDiagnosisScreen())),
            ).animate(delay: 150.ms).fadeIn(duration: 400.ms).slideY(begin: 0.2, end: 0)),
            const SizedBox(width: 10),
            Expanded(child: _FeatureCard(
              gradient: const LinearGradient(colors: [Color(0xFF059669), Color(0xFF065F46)], begin: Alignment.topLeft, end: Alignment.bottomRight),
              icon: Icons.workspace_premium_rounded,
              title: 'Home Care Plan',
              subtitle: 'Save 40% monthly',
              tag: 'From PKR 1,999',
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SubscriptionScreen())),
            ).animate(delay: 200.ms).fadeIn(duration: 400.ms).slideY(begin: 0.2, end: 0)),
          ]),
        ),

        const SizedBox(height: 10),

        // Before/After proof row card
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: GestureDetector(
            onTap: () {
              final bookings = context.read<AppProvider>().bookings;
              if (bookings.isNotEmpty) {
                Navigator.push(context, MaterialPageRoute(builder: (_) => BeforeAfterProofScreen(booking: bookings.first)));
              } else {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No active bookings. Book a service first!')));
              }
            },
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(18),
                boxShadow: AppColors.softShadow,
                border: Border.all(color: AppColors.success.withValues(alpha: 0.2)),
              ),
              child: Row(children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [AppColors.success.withValues(alpha: 0.15), AppColors.success.withValues(alpha: 0.05)]),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(Icons.compare_rounded, color: AppColors.success, size: 24),
                ),
                const SizedBox(width: 12),
                const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Before/After Photo Proof', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.textPrimary)),
                  SizedBox(height: 2),
                  Text('Compare work quality · Release payment safely', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                ])),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(color: AppColors.success.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
                  child: const Text('Protected', style: TextStyle(color: AppColors.success, fontSize: 10, fontWeight: FontWeight.w700)),
                ),
              ]),
            ),
          ),
        ).animate(delay: 250.ms).fadeIn(duration: 400.ms).slideX(begin: 0.1, end: 0),
      ],
    );
  }
}

class _FeatureCard extends StatelessWidget {
  final Gradient gradient;
  final IconData icon;
  final String title;
  final String subtitle;
  final String tag;
  final VoidCallback onTap;

  const _FeatureCard({required this.gradient, required this.icon, required this.title, required this.subtitle, required this.tag, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [BoxShadow(color: (gradient as LinearGradient).colors.first.withValues(alpha: 0.3), blurRadius: 16, offset: const Offset(0, 5))],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: Colors.white, size: 22),
          ),
          const SizedBox(height: 12),
          Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14)),
          const SizedBox(height: 3),
          Text(subtitle, style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 10, height: 1.3)),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(8)),
            child: Text(tag, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600)),
          ),
        ]),
      ),
    );
  }
}

class _LocationPromptCard extends StatelessWidget {
  final AppProvider appProvider;

  const _LocationPromptCard({required this.appProvider});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => _MapLocationPicker(appProvider: appProvider),
        ),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 20),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [AppColors.primary.withValues(alpha: 0.06), AppColors.accent.withValues(alpha: 0.04)]),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.primary.withValues(alpha: 0.15), width: 1.5),
          boxShadow: [BoxShadow(color: AppColors.primary.withValues(alpha: 0.06), blurRadius: 16, offset: const Offset(0, 4))],
        ),
        child: Row(children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [AppColors.primary, AppColors.primaryDark]),
              borderRadius: BorderRadius.circular(14),
              boxShadow: [BoxShadow(color: AppColors.primary.withValues(alpha: 0.3), blurRadius: 10, offset: const Offset(0, 4))],
            ),
            child: const Icon(Icons.my_location_rounded, color: Colors.white, size: 24),
          ),
          const SizedBox(width: 14),
          const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Set your location', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.primary, fontSize: 15)),
            SizedBox(height: 3),
            Text('Find verified pros near you right now', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ])),
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(10)),
            child: const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 16),
          ),
        ]),
      ),
    ).animate().fadeIn(duration: 400.ms).slideY(begin: 0.1, end: 0);
  }
}

// ─── Facebook-Marketplace style map location picker ──────────────────────────

class _MapLocationPicker extends StatefulWidget {
  final AppProvider appProvider;
  const _MapLocationPicker({required this.appProvider});

  @override
  State<_MapLocationPicker> createState() => _MapLocationPickerState();
}

class _MapLocationPickerState extends State<_MapLocationPicker> {
  late final MapController _mapCtrl;
  late final ValueNotifier<LatLng> _centerN;
  late final ValueNotifier<double> _radiusN;
  final _nameN = ValueNotifier<String>('Drag map to select area');
  bool _loadingGps = false;
  Timer? _geocodeTimer;

  static const _defaultCenter = LatLng(30.3753, 69.3451); // Pakistan

  @override
  void initState() {
    super.initState();
    _mapCtrl = MapController();
    final prov = widget.appProvider;
    final initCenter = prov.filterLat != null
        ? LatLng(prov.filterLat!, prov.filterLng!)
        : _defaultCenter;
    _centerN = ValueNotifier(initCenter);
    _radiusN = ValueNotifier(prov.distanceRadius);
    if (prov.filterLat != null) {
      _nameN.value = prov.locationLabel.split(' •').first;
    }
  }

  @override
  void dispose() {
    _geocodeTimer?.cancel();
    _centerN.dispose();
    _radiusN.dispose();
    _nameN.dispose();
    super.dispose();
  }

  void _onMapMoved(MapCamera camera, bool hasGesture) {
    if (!hasGesture) return;
    _centerN.value = camera.center;
    _geocodeTimer?.cancel();
    _geocodeTimer = Timer(
      const Duration(milliseconds: 700),
      () => _reverseGeocode(camera.center),
    );
  }

  Future<void> _reverseGeocode(LatLng pos) async {
    try {
      final resp = await http.get(
        Uri.parse(
          'https://nominatim.openstreetmap.org/reverse?format=json'
          '&lat=${pos.latitude}&lon=${pos.longitude}',
        ),
        headers: {'User-Agent': 'HandyPro/1.0'},
      ).timeout(const Duration(seconds: 5));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final addr = (data['address'] as Map<String, dynamic>?) ?? {};
        final name = (addr['city'] ??
                addr['town'] ??
                addr['suburb'] ??
                addr['county'] ??
                'Selected Area')
            as String;
        _nameN.value = name;
      }
    } catch (_) {}
  }

  Future<void> _useMyLocation() async {
    setState(() => _loadingGps = true);
    try {
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings:
            const LocationSettings(accuracy: LocationAccuracy.medium),
      ).timeout(const Duration(seconds: 10));
      final ll = LatLng(pos.latitude, pos.longitude);
      _centerN.value = ll;
      _mapCtrl.move(ll, 13);
      _reverseGeocode(ll);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('GPS error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingGps = false);
    }
  }

  void _apply() {
    final center = _centerN.value;
    final radius = _radiusN.value;
    final name = _nameN.value;
    widget.appProvider.setMapLocation(
      lat: center.latitude,
      lng: center.longitude,
      radiusKm: radius,
      label: '$name • ${radius.toInt()} km',
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.of(context).padding.bottom;
    return Scaffold(
      body: Stack(
        children: [
          // ── Map ──────────────────────────────────────────────────────
          Positioned.fill(
            child: FlutterMap(
              mapController: _mapCtrl,
              options: MapOptions(
                initialCenter: _centerN.value,
                initialZoom: 11,
                onPositionChanged: _onMapMoved,
              ),
              children: [
                TileLayer(
                  urlTemplate:
                      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.challenge2',
                  maxNativeZoom: 18,
                ),
                ValueListenableBuilder<LatLng>(
                  valueListenable: _centerN,
                  builder: (_, center, __) => ValueListenableBuilder<double>(
                    valueListenable: _radiusN,
                    builder: (_, radius, __) => CircleLayer(
                      circles: [
                        CircleMarker(
                          point: center,
                          radius: radius * 1000,
                          useRadiusInMeter: true,
                          color: AppColors.primary.withValues(alpha: 0.15),
                          borderColor: AppColors.primary,
                          borderStrokeWidth: 2,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── Center pin (icon tip = exact map center) ──────────────
          Positioned.fill(
            child: IgnorePointer(
              child: Center(
                child: Transform.translate(
                  offset: const Offset(0, -20),
                  child: const Icon(
                    Icons.location_on,
                    color: AppColors.primary,
                    size: 40,
                    shadows: [Shadow(color: Colors.black38, blurRadius: 8)],
                  ),
                ),
              ),
            ),
          ),

          // ── Top bar ───────────────────────────────────────────────
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                child: Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  elevation: 4,
                  shadowColor: Colors.black26,
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back_ios_new, size: 18),
                        onPressed: () => Navigator.pop(context),
                      ),
                      const Text(
                        'Set Location',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // ── My Location button ────────────────────────────────────
          Positioned(
            right: 16,
            bottom: 224,
            child: FloatingActionButton.small(
              backgroundColor: Colors.white,
              elevation: 4,
              heroTag: 'map_gps',
              onPressed: _loadingGps ? null : _useMyLocation,
              child: _loadingGps
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location_rounded,
                      color: AppColors.primary),
            ),
          ),

          // ── Bottom panel ──────────────────────────────────────────
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Material(
              color: Colors.white,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
              elevation: 16,
              shadowColor: Colors.black26,
              child: Padding(
                padding:
                    EdgeInsets.fromLTRB(20, 16, 20, safeBottom + 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.divider,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Location name
                    ValueListenableBuilder<String>(
                      valueListenable: _nameN,
                      builder: (_, name, __) => Row(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color:
                                  AppColors.primary.withValues(alpha: 0.1),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.location_on,
                                color: AppColors.primary, size: 16),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              name,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Radius
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Search Radius',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        ValueListenableBuilder<double>(
                          valueListenable: _radiusN,
                          builder: (_, r, __) => Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${r.toInt()} km',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    ValueListenableBuilder<double>(
                      valueListenable: _radiusN,
                      builder: (_, r, __) => Slider(
                        value: r,
                        min: 5,
                        max: 100,
                        divisions: 19,
                        activeColor: AppColors.primary,
                        onChanged: (v) => _radiusN.value = v,
                      ),
                    ),
                    const SizedBox(height: 8),

                    ElevatedButton(
                      onPressed: _apply,
                      child: const Text('Apply Location'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchTab extends StatefulWidget {
  const _SearchTab();

  @override
  State<_SearchTab> createState() => _SearchTabState();
}

class _SearchTabState extends State<_SearchTab> {
  final _ctrl = TextEditingController();
  List<ServiceProvider> _results = [];
  List<CategoryModel> _catResults = [];

  void _search(String q) {
    if (q.trim().isEmpty) {
      setState(() {
        _results = [];
        _catResults = [];
      });
      return;
    }
    final lower = q.toLowerCase();
    setState(() {
      _results = MockData.providers
          .where((p) =>
              p.name.toLowerCase().contains(lower) ||
              p.categoryName.toLowerCase().contains(lower) ||
              p.city.toLowerCase().contains(lower) ||
              p.skills.any((s) => s.toLowerCase().contains(lower)))
          .toList();
      _catResults = MockData.categories
          .where((c) => c.name.toLowerCase().contains(lower))
          .toList();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _ctrl,
          autofocus: false,
          onChanged: _search,
          decoration: InputDecoration(
            hintText: 'Search services, pros...',
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none),
            filled: true,
            fillColor: AppColors.background,
            prefixIcon: const Icon(Icons.search),
            contentPadding: const EdgeInsets.symmetric(vertical: 10),
          ),
        ),
      ),
      body: _ctrl.text.isEmpty
          ? _SearchSuggestions(onSearch: (term) {
              _ctrl.text = term;
              _search(term);
            })
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_catResults.isNotEmpty) ...[
                  const Text('Categories',
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                          fontSize: 13)),
                  const SizedBox(height: 8),
                  ..._catResults.map((c) => ListTile(
                        leading: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                                color: c.color.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(10)),
                            child: Icon(c.icon, color: c.color, size: 20)),
                        title: Text(c.name,
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text('${c.providerCount} providers'),
                        onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) =>
                                    CategoryProvidersScreen(category: c))),
                      )),
                  const Divider(),
                ],
                if (_results.isNotEmpty) ...[
                  const Text('Professionals',
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                          fontSize: 13)),
                  const SizedBox(height: 8),
                  ..._results.map((p) => ProviderCard(
                      provider: p,
                      onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) =>
                                  ProviderProfileScreen(provider: p))))),
                ],
                if (_results.isEmpty && _catResults.isEmpty)
                  const Center(
                      child: Padding(
                          padding: EdgeInsets.only(top: 60),
                          child: Text('No results found',
                              style:
                                  TextStyle(color: AppColors.textSecondary)))),
              ],
            ),
    );
  }
}

class _SearchSuggestions extends StatelessWidget {
  final Function(String) onSearch;
  // ignore: prefer_const_constructors_in_immutables
  _SearchSuggestions({required this.onSearch});

  final _popular = [
    'Plumber',
    'Electrician',
    'AC Repair',
    'Home Cleaning',
    'Carpenter',
    'Painter'
  ];

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Popular Searches',
            style: TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
                fontSize: 13)),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _popular
              .map((s) => ActionChip(
                    label: Text(s),
                    onPressed: () => onSearch(s),
                  ))
              .toList(),
        ),
        const SizedBox(height: 24),
        const Text('All Categories',
            style: TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
                fontSize: 13)),
        const SizedBox(height: 12),
        ...MockData.categories.map((c) => ListTile(
              leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                      color: c.color.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10)),
                  child: Icon(c.icon, color: c.color, size: 20)),
              title: Text(c.name,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text('${c.providerCount} providers'),
              trailing: const Icon(Icons.arrow_forward_ios,
                  size: 14, color: AppColors.textLight),
              onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => CategoryProvidersScreen(category: c))),
            )),
      ],
    );
  }
}

class _BookingsTab extends StatefulWidget {
  const _BookingsTab();

  @override
  State<_BookingsTab> createState() => _BookingsTabState();
}

class _BookingsTabState extends State<_BookingsTab>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bookings = context.watch<AppProvider>().bookings;
    final active = bookings
        .where((b) =>
            b.status == BookingStatus.inProgress ||
            b.status == BookingStatus.confirmed)
        .toList();
    final pending =
        bookings.where((b) => b.status == BookingStatus.pending).toList();
    final history = bookings
        .where((b) =>
            b.status == BookingStatus.completed ||
            b.status == BookingStatus.cancelled)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Bookings'),
        bottom: TabBar(
          controller: _tabCtrl,
          tabs: [
            Tab(text: 'Active (${active.length})'),
            Tab(text: 'Pending (${pending.length})'),
            Tab(text: 'History (${history.length})'),
          ],
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.textSecondary,
          indicatorColor: AppColors.primary,
        ),
      ),
      body: TabBarView(
        controller: _tabCtrl,
        children: [
          _BookingList(bookings: active),
          _BookingList(bookings: pending),
          _BookingList(bookings: history),
        ],
      ),
    );
  }
}

class _BookingList extends StatelessWidget {
  final List<Booking> bookings;
  const _BookingList({required this.bookings});

  @override
  Widget build(BuildContext context) {
    if (bookings.isEmpty) {
      return const Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.receipt_long_outlined, size: 60, color: AppColors.textLight),
        SizedBox(height: 12),
        Text('No bookings here',
            style: TextStyle(color: AppColors.textSecondary)),
      ]));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: bookings.length,
      itemBuilder: (_, i) => _BookingCard(booking: bookings[i]),
    );
  }
}

class _BookingCard extends StatelessWidget {
  final Booking booking;
  const _BookingCard({required this.booking});

  void _showReviewSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ReviewSheet(booking: booking),
    );
  }

  void _showCancelDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Cancel Booking?'),
        content: Text(
          'Are you sure you want to cancel your booking with ${booking.providerName}?\n\nThis action cannot be undone.',
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 13, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Keep Booking'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              context.read<AppProvider>().updateBookingStatus(booking.id, BookingStatus.cancelled);
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Yes, Cancel'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isCompleted = booking.status == BookingStatus.completed;
    final isCancellable = booking.status == BookingStatus.pending ||
        booking.status == BookingStatus.confirmed;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider, width: 0.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            CircleAvatar(
                radius: 22,
                backgroundColor: booking.providerAvatarColor,
                child: Text(booking.providerInitials,
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13))),
            const SizedBox(width: 10),
            Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(booking.providerName,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              Text(booking.categoryName,
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ])),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                  color: booking.status.color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20)),
              child: Text(booking.status.label,
                  style: TextStyle(
                      color: booking.status.color, fontSize: 11, fontWeight: FontWeight.w600)),
            ),
          ]),
          const Divider(height: 20),
          Row(children: [
            const Icon(Icons.calendar_today_outlined, size: 14, color: AppColors.textLight),
            const SizedBox(width: 4),
            Text('${booking.scheduledDate.day}/${booking.scheduledDate.month}/${booking.scheduledDate.year}',
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            const SizedBox(width: 16),
            const Icon(Icons.location_on_outlined, size: 14, color: AppColors.textLight),
            const SizedBox(width: 4),
            Expanded(
                child: Text(booking.address,
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    overflow: TextOverflow.ellipsis)),
          ]),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Expanded(
              child: Text(booking.serviceName,
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                  overflow: TextOverflow.ellipsis),
            ),
            Text('${booking.currency} ${booking.totalAmount.toStringAsFixed(0)}',
                style: const TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.primary)),
          ]),
          if (isCompleted && !booking.isReviewed) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _showReviewSheet(context),
                icon: const Icon(Icons.star_outline, size: 16),
                label: const Text('Leave a Review'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.star,
                  side: const BorderSide(color: AppColors.star),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
          ],
          if (isCompleted && booking.isReviewed) ...[
            const SizedBox(height: 8),
            Row(children: const [
              Icon(Icons.check_circle, color: AppColors.success, size: 14),
              SizedBox(width: 4),
              Text('Review submitted', style: TextStyle(fontSize: 12, color: AppColors.success)),
            ]),
          ],
          if (isCancellable) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _showCancelDialog(context),
                icon: const Icon(Icons.cancel_outlined, size: 16),
                label: const Text('Cancel Booking'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.error,
                  side: const BorderSide(color: AppColors.error),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
          ],
          if (booking.status == BookingStatus.confirmed ||
              booking.status == BookingStatus.inProgress) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  final sp = MockData.providers
                      .where((p) => p.id == booking.providerId)
                      .firstOrNull;
                  if (sp != null) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => LiveTrackingScreen(
                          provider: sp,
                          estimatedMinutes: 25,
                          bookingId: booking.id,
                        ),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.location_on_outlined, size: 16),
                label: const Text('Track Provider'),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 40),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
          ],
        ]),
      ),
    );
  }
}

// ─── Review Bottom Sheet ───────────────────────────────────────────────────────

class _ReviewSheet extends StatefulWidget {
  final Booking booking;
  const _ReviewSheet({required this.booking});

  @override
  State<_ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends State<_ReviewSheet> {
  double _rating = 5;
  final _commentCtrl = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    await Future.delayed(const Duration(milliseconds: 800));
    if (!mounted) return;
    context.read<AppProvider>().markBookingReviewed(widget.booking.id);
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Review submitted! Thank you.'), backgroundColor: AppColors.success),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 40, height: 4,
            decoration: BoxDecoration(color: AppColors.divider, borderRadius: BorderRadius.circular(2))),
        const SizedBox(height: 20),
        CircleAvatar(radius: 28, backgroundColor: widget.booking.providerAvatarColor,
            child: Text(widget.booking.providerInitials,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16))),
        const SizedBox(height: 12),
        Text(widget.booking.providerName,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        Text(widget.booking.serviceName,
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
            maxLines: 1, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 20),
        const Text('How was the service?',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        const SizedBox(height: 12),
        RatingBar.builder(
          initialRating: _rating,
          minRating: 1,
          itemCount: 5,
          itemSize: 40,
          itemBuilder: (_, __) => const Icon(Icons.star_rounded, color: AppColors.star),
          onRatingUpdate: (r) => setState(() => _rating = r),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _commentCtrl,
          maxLines: 3,
          decoration: InputDecoration(
            hintText: 'Share your experience (optional)...',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            contentPadding: const EdgeInsets.all(12),
          ),
        ),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: _submitting ? null : _submit,
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(double.infinity, 52),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          child: _submitting
              ? const SizedBox(width: 20, height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Text('Submit Review', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }
}

class _ChatsTab extends StatelessWidget {
  const _ChatsTab();

  @override
  Widget build(BuildContext context) {
    final chats = context.watch<AppProvider>().chats;
    return Scaffold(
      appBar: AppBar(title: const Text('Messages')),
      body: chats.isEmpty
          ? const Center(
              child: Text('No messages yet',
                  style: TextStyle(color: AppColors.textSecondary)))
          : ListView.builder(
              itemCount: chats.length,
              itemBuilder: (_, i) => _ChatTile(chat: chats[i]),
            ),
    );
  }
}

class _ChatTile extends StatelessWidget {
  final ChatConversation chat;
  const _ChatTile({required this.chat});

  @override
  Widget build(BuildContext context) {
    final time = _formatTime(chat.lastMessageTime);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      leading: Stack(children: [
        CircleAvatar(
            radius: 26,
            backgroundColor: chat.otherPersonColor,
            child: Text(chat.otherPersonInitials,
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w700))),
        Positioned(
            bottom: 0,
            right: 0,
            child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                    color: chat.isOnline ? AppColors.online : AppColors.offline,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2)))),
      ]),
      title: Row(children: [
        Expanded(
            child: Text(chat.otherPersonName,
                style: const TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 14))),
        Text(time,
            style: const TextStyle(fontSize: 11, color: AppColors.textLight)),
      ]),
      subtitle: Row(children: [
        Expanded(
            child: Text(chat.lastMessage,
                style: TextStyle(
                    fontSize: 12,
                    color: chat.unreadCount > 0
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                    fontWeight: chat.unreadCount > 0
                        ? FontWeight.w600
                        : FontWeight.normal),
                maxLines: 1,
                overflow: TextOverflow.ellipsis)),
        if (chat.unreadCount > 0)
          Container(
              width: 18,
              height: 18,
              margin: const EdgeInsets.only(left: 4),
              decoration: const BoxDecoration(
                  color: AppColors.primary, shape: BoxShape.circle),
              child: Center(
                  child: Text('${chat.unreadCount}',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700)))),
      ]),
      onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => _ChatDetailScreen(conversation: chat))),
    );
  }

  String _formatTime(DateTime t) {
    final now = DateTime.now();
    final diff = now.difference(t);
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    return '${t.day}/${t.month}';
  }
}

class _ChatDetailScreen extends StatefulWidget {
  final ChatConversation conversation;
  const _ChatDetailScreen({required this.conversation});

  @override
  State<_ChatDetailScreen> createState() => _ChatDetailScreenState();
}

class _ChatDetailScreenState extends State<_ChatDetailScreen> {
  final _ctrl = TextEditingController();
  final _scroll = ScrollController();
  late List<ChatMessage> _messages;

  @override
  void initState() {
    super.initState();
    _messages = MockData.sampleMessages(widget.conversation.id);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _send() {
    if (_ctrl.text.trim().isEmpty) return;
    setState(() {
      _messages.add(ChatMessage(
          id: DateTime.now().toString(),
          senderId: 'me',
          text: _ctrl.text.trim(),
          timestamp: DateTime.now(),
          isMe: true));
      _ctrl.clear();
    });
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          Stack(children: [
            CircleAvatar(
                radius: 18,
                backgroundColor: widget.conversation.otherPersonColor,
                child: Text(widget.conversation.otherPersonInitials,
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 12))),
            Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                        color: widget.conversation.isOnline
                            ? AppColors.online
                            : AppColors.offline,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5)))),
          ]),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.conversation.otherPersonName,
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            Text(widget.conversation.isOnline ? 'Online' : 'Offline',
                style: TextStyle(
                    fontSize: 11,
                    color: widget.conversation.isOnline
                        ? AppColors.online
                        : AppColors.textLight)),
          ]),
        ]),
        actions: [
          IconButton(
            icon: const Icon(Icons.call_outlined),
            onPressed: () => launchUrl(Uri.parse('tel:03001234567')),
          ),
          const Icon(Icons.videocam_outlined),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: ListView.builder(
            controller: _scroll,
            padding: const EdgeInsets.all(16),
            itemCount: _messages.length,
            itemBuilder: (_, i) => _MessageBubble(msg: _messages[i]),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(top: BorderSide(color: AppColors.divider))),
          child: Row(children: [
            IconButton(
                icon: const Icon(Icons.attach_file_outlined,
                    color: AppColors.textLight),
                onPressed: () {}),
            Expanded(
                child: TextField(
                    controller: _ctrl,
                    decoration: InputDecoration(
                        hintText: 'Type a message...',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide:
                                const BorderSide(color: AppColors.divider)),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 10)))),
            const SizedBox(width: 8),
            GestureDetector(
                onTap: _send,
                child: Container(
                    width: 44,
                    height: 44,
                    decoration: const BoxDecoration(
                        color: AppColors.primary, shape: BoxShape.circle),
                    child:
                        const Icon(Icons.send, color: Colors.white, size: 20))),
          ]),
        ),
      ]),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final ChatMessage msg;
  const _MessageBubble({required this.msg});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: msg.isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints:
            BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.72),
        decoration: BoxDecoration(
          color: msg.isMe ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(msg.isMe ? 16 : 4),
            bottomRight: Radius.circular(msg.isMe ? 4 : 16),
          ),
          border: msg.isMe ? null : Border.all(color: AppColors.divider),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(msg.text,
              style: TextStyle(
                  color: msg.isMe ? Colors.white : AppColors.textPrimary,
                  fontSize: 14)),
          const SizedBox(height: 4),
          Text(
              '${msg.timestamp.hour.toString().padLeft(2, '0')}:${msg.timestamp.minute.toString().padLeft(2, '0')}',
              style: TextStyle(
                  fontSize: 10,
                  color: msg.isMe
                      ? Colors.white.withValues(alpha: 0.7)
                      : AppColors.textLight)),
        ]),
      ),
    );
  }
}

class _ProfileTab extends StatelessWidget {
  const _ProfileTab();

  void _editProfile(BuildContext context, AppProvider provider) {
    final ctrl = TextEditingController(text: provider.userName);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Edit Profile'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(labelText: 'Full Name', prefixIcon: Icon(Icons.person_outline)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () { provider.updateUserName(ctrl.text.trim()); Navigator.pop(ctx); },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _showAddresses(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Saved Addresses', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          _addrTile(Icons.home_outlined, 'Home', 'House #12, Street 5, DHA Phase 2, Lahore'),
          _addrTile(Icons.work_outline, 'Office', 'Office #301, Blue Area, Islamabad'),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () {},
            icon: const Icon(Icons.add),
            label: const Text('Add New Address'),
            style: OutlinedButton.styleFrom(minimumSize: const Size(double.infinity, 48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          ),
        ]),
      ),
    );
  }

  Widget _addrTile(IconData icon, String label, String addr) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Container(width: 40, height: 40, decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)), child: Icon(icon, color: AppColors.primary, size: 20)),
    title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
    subtitle: Text(addr, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
    trailing: const Icon(Icons.edit_outlined, size: 18, color: AppColors.textLight),
  );

  void _showPayments(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Payment Methods', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          _payTile('JazzCash', '0300-1234567', Icons.phone_android, const Color(0xFFD10000)),
          _payTile('EasyPaisa', '0333-9876543', Icons.phone_android, const Color(0xFF4CAF50)),
          _payTile('Bank Transfer', 'HBL — ****4521', Icons.account_balance_outlined, AppColors.primary),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: () {},
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Add Payment Method'),
            style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          ),
        ]),
      ),
    );
  }

  Widget _payTile(String name, String detail, IconData icon, Color color) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Container(width: 40, height: 40, decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)), child: Icon(icon, color: color, size: 20)),
    title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
    subtitle: Text(detail, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
    trailing: const Icon(Icons.check_circle, color: AppColors.success, size: 18),
  );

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
              ('How do I book a service?', 'Tap any category or use AI Agent to find providers. Select a provider, choose a package, and confirm booking.'),
              ('How do I cancel a booking?', 'Go to Bookings tab → select booking → tap Cancel. Free cancellation up to 2 hours before appointment.'),
              ('How is payment handled?', 'Pay after the job is done. We support JazzCash, EasyPaisa, and bank transfer.'),
              ('Provider didn\'t show up?', 'Go to Bookings → tap the booking → Report Issue. We\'ll refund within 24 hours.'),
              ('How to contact support?', 'Email: support@handypro.pk\nWhatsApp: 0311-HANDYPRO'),
            ].map((faq) => ExpansionTile(
              title: Text(faq.$1, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              children: [Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: Text(faq.$2, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.5)))],
            )),
          ],
        ),
      ),
    );
  }

  void _showChangePassword(BuildContext context) {
    final passCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    bool obscure1 = true;
    bool obscure2 = true;
    bool loading = false;
    bool success = false;
    String? error;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.only(
            left: 24, right: 24, top: 24,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 32,
          ),
          child: success
              ? Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.check_circle_outline,
                      color: AppColors.success, size: 52),
                  const SizedBox(height: 12),
                  const Text('Password Changed!',
                      style: TextStyle(
                          fontSize: 20, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  const Text('Your password has been updated successfully.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary)),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: ElevatedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 48),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12))),
                    child: const Text('Done'),
                  ),
                ])
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Change Password',
                        style: TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    const Text('Enter and confirm your new password.',
                        style: TextStyle(color: AppColors.textSecondary)),
                    const SizedBox(height: 20),
                    StatefulBuilder(builder: (_, ss) => TextField(
                      controller: passCtrl,
                      obscureText: obscure1,
                      decoration: InputDecoration(
                        labelText: 'New Password',
                        prefixIcon: const Icon(Icons.lock_outline),
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          icon: Icon(obscure1
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined),
                          onPressed: () =>
                              ss(() => obscure1 = !obscure1),
                        ),
                      ),
                    )),
                    const SizedBox(height: 12),
                    StatefulBuilder(builder: (_, ss) => TextField(
                      controller: confirmCtrl,
                      obscureText: obscure2,
                      decoration: InputDecoration(
                        labelText: 'Confirm Password',
                        prefixIcon: const Icon(Icons.lock_outline),
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          icon: Icon(obscure2
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined),
                          onPressed: () =>
                              ss(() => obscure2 = !obscure2),
                        ),
                      ),
                    )),
                    if (error != null) ...[
                      const SizedBox(height: 10),
                      Text(error!,
                          style: const TextStyle(
                              color: AppColors.error, fontSize: 13)),
                    ],
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: loading
                          ? null
                          : () async {
                              final p = passCtrl.text;
                              final c = confirmCtrl.text;
                              if (p.length < 8) {
                                setS(() => error =
                                    'Minimum 8 characters required');
                                return;
                              }
                              if (p != c) {
                                setS(() =>
                                    error = 'Passwords do not match');
                                return;
                              }
                              setS(() {
                                loading = true;
                                error = null;
                              });
                              if (SupabaseService.isConfigured) {
                                final err =
                                    await SupabaseService.updatePassword(p);
                                if (!ctx.mounted) return;
                                if (err != null) {
                                  setS(() {
                                    loading = false;
                                    error = err;
                                  });
                                  return;
                                }
                              } else {
                                await Future.delayed(
                                    const Duration(milliseconds: 600));
                                if (!ctx.mounted) return;
                              }
                              setS(() {
                                loading = false;
                                success = true;
                              });
                            },
                      style: ElevatedButton.styleFrom(
                          minimumSize: const Size(double.infinity, 48),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12))),
                      child: loading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white))
                          : const Text('Update Password'),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  void _showPrivacy(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.5,
        builder: (_, ctrl) => ListView(
          controller: ctrl,
          padding: const EdgeInsets.all(20),
          children: [
            const Text('Privacy & Security', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            _privacyItem(Icons.lock_outline, 'Data Encryption', 'All your data is encrypted end-to-end using industry-standard AES-256.'),
            _privacyItem(Icons.visibility_off_outlined, 'No Data Selling', 'We never sell your personal information to third parties.'),
            _privacyItem(Icons.security_outlined, 'Secure Payments', 'All payment info is processed through PCI-DSS compliant gateways.'),
            _privacyItem(Icons.delete_outline, 'Delete Account', 'You can request full account deletion at any time from settings.'),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: () {}, style: OutlinedButton.styleFrom(minimumSize: const Size(double.infinity, 48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), child: const Text('View Full Privacy Policy')),
          ],
        ),
      ),
    );
  }

  Widget _privacyItem(IconData icon, String title, String desc) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(width: 40, height: 40, decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)), child: Icon(icon, color: AppColors.primary, size: 20)),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        const SizedBox(height: 2),
        Text(desc, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4)),
      ])),
    ]),
  );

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
              Container(width: 80, height: 80,
                  decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                  child: const Icon(Icons.person, color: Colors.white, size: 44)),
              const SizedBox(height: 12),
              Text(provider.userName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              Text(provider.userEmail, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
              const SizedBox(height: 16),
              Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                _StatItem(label: 'Bookings', value: '${provider.bookings.length}'),
                _StatItem(label: 'Favorites', value: '${provider.favorites.length}'),
                _StatItem(label: 'Reviews', value: '4.8 ⭐'),
              ]),
            ]),
          ),
          const SizedBox(height: 12),
          _ProfileSection(items: [
            _ProfileTile(icon: Icons.person_outline, title: 'Edit Profile', onTap: () => _editProfile(context, provider)),
            _ProfileTile(icon: Icons.location_on_outlined, title: 'Saved Addresses', onTap: () => _showAddresses(context)),
            _ProfileTile(icon: Icons.payment_outlined, title: 'Payment Methods', onTap: () => _showPayments(context)),
            _ProfileTile(icon: Icons.favorite_outline, title: 'Favorites', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => _FavoritesScreen(favorites: provider.favorites)))),
          ]),
          _ProfileSection(items: [
            _ProfileTile(icon: Icons.notifications_outlined, title: 'Notifications', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const _NotificationsScreen()))),
            _ProfileTile(icon: Icons.lock_outline, title: 'Change Password', onTap: () => _showChangePassword(context)),
            _ProfileTile(icon: Icons.security_outlined, title: 'Privacy & Security', onTap: () => _showPrivacy(context)),
            _ProfileTile(icon: Icons.help_outline, title: 'Help & Support', onTap: () => _showHelp(context)),
            _ProfileTile(icon: Icons.star_outline, title: 'Rate the App', onTap: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Thank you for your support! ⭐')))),
          ]),
          // ── Dark Mode & Mode Switch ─────────────────────────
          Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.divider, width: 0.5),
            ),
            child: Column(
              children: [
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
                      color: const Color(0xFF10B981).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.swap_horiz_rounded,
                        color: Color(0xFF10B981), size: 20),
                  ),
                  title: const Text('Switch to Seller Mode',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                  subtitle: const Text('Offer your services',
                      style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                  trailing: const Icon(Icons.arrow_forward_ios,
                      size: 14, color: AppColors.textLight),
                  onTap: () {
                    provider.setRole(UserRole.seller);
                    Navigator.pushReplacementNamed(context, '/seller-home');
                  },
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: OutlinedButton(
              onPressed: () { provider.logout(); Navigator.pushReplacementNamed(context, '/role-selection'); },
              style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.error,
                  side: const BorderSide(color: AppColors.error),
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              child: const Text('Sign Out'),
            ),
          ),
        ],
      ),
    );
  }
}

class _FavoritesScreen extends StatelessWidget {
  final List<ServiceProvider> favorites;
  const _FavoritesScreen({required this.favorites});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Favorites')),
      body: favorites.isEmpty
          ? const Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.favorite_border, size: 64, color: AppColors.textLight),
              SizedBox(height: 12),
              Text('No favorites yet', style: TextStyle(color: AppColors.textSecondary, fontSize: 16)),
              SizedBox(height: 6),
              Text('Tap ♡ on a provider to save them here', style: TextStyle(color: AppColors.textLight, fontSize: 13)),
            ]))
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: favorites.length,
              itemBuilder: (_, i) => ProviderCard(
                provider: favorites[i],
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProviderProfileScreen(provider: favorites[i]))),
              ),
            ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final String label;
  final String value;
  const _StatItem({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Column(children: [
        Text(value,
            style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.primary)),
        Text(label,
            style:
                const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      ]);
}

class _ProfileSection extends StatelessWidget {
  final List<Widget> items;
  const _ProfileSection({required this.items});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.divider, width: 0.5)),
      child: Column(children: items),
    );
  }
}

class _ProfileTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  const _ProfileTile(
      {required this.icon, required this.title, required this.onTap});

  @override
  Widget build(BuildContext context) => ListTile(
        leading: Icon(icon, color: AppColors.primary, size: 22),
        title: Text(title,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
        trailing: const Icon(Icons.arrow_forward_ios,
            size: 14, color: AppColors.textLight),
        onTap: onTap,
      );
}

class _NotificationsScreen extends StatelessWidget {
  const _NotificationsScreen();

  final _notifs = const [
    (
      'Muhammad Ali',
      'Your booking has been confirmed!',
      Icons.check_circle,
      Color(0xFF10B981),
      '2m ago'
    ),
    (
      'HandyPro',
      '20% off on your next booking. Use HANDY20',
      Icons.local_offer,
      Color(0xFF8B5CF6),
      '1h ago'
    ),
    (
      'Kamran Javed',
      'AC service completed. Please rate your experience',
      Icons.star,
      Color(0xFFF59E0B),
      '3h ago'
    ),
    (
      'HandyPro',
      'New professionals available in your area',
      Icons.person_add,
      Color(0xFF3B82F6),
      '1d ago'
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _notifs.length,
        itemBuilder: (_, i) {
          final n = _notifs[i];
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.divider, width: 0.5)),
            child: Row(children: [
              Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                      color: n.$4.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12)),
                  child: Icon(n.$3, color: n.$4, size: 22)),
              const SizedBox(width: 12),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(n.$1,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 13)),
                    const SizedBox(height: 2),
                    Text(n.$2,
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.textSecondary)),
                  ])),
              Text(n.$5,
                  style: const TextStyle(
                      fontSize: 11, color: AppColors.textLight)),
            ]),
          );
        },
      ),
    );
  }
}
