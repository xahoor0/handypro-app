import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';

class RoleSelectionScreen extends StatelessWidget {
  const RoleSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          // Top gradient blob
          Positioned(
            top: -40,
            right: -60,
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [
                  AppColors.primary.withValues(alpha: 0.12),
                  Colors.transparent,
                ]),
              ),
            ),
          ),
          Positioned(
            top: 80,
            left: -80,
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [
                  AppColors.accent.withValues(alpha: 0.08),
                  Colors.transparent,
                ]),
              ),
            ),
          ),

          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 32),

                  // Logo
                  Row(children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppColors.primary, AppColors.primaryDark],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: AppColors.primaryShadow,
                      ),
                      child: const Icon(Icons.home_repair_service, color: Colors.white, size: 26),
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      'HandyPro',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.primary),
                    ),
                  ]).animate().fadeIn(duration: 500.ms).slideX(begin: -0.2, end: 0),

                  const SizedBox(height: 52),

                  const Text(
                    'Welcome\nBack! 👋',
                    style: TextStyle(fontSize: 38, fontWeight: FontWeight.w800, color: AppColors.textPrimary, height: 1.15, letterSpacing: -1),
                  ).animate(delay: 150.ms).fadeIn(duration: 500.ms).slideY(begin: 0.2, end: 0),

                  const SizedBox(height: 10),

                  const Text(
                    'Choose how you\'d like to continue',
                    style: TextStyle(fontSize: 16, color: AppColors.textSecondary, height: 1.5),
                  ).animate(delay: 250.ms).fadeIn(duration: 500.ms),

                  const SizedBox(height: 44),

                  // Buyer card
                  _RoleCard(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF2563EB), Color(0xFF1D4ED8)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    icon: Icons.search_rounded,
                    badge: 'For Customers',
                    title: 'Find a Pro',
                    subtitle: 'Book skilled professionals for plumbing, electrical, AC repair & 13 more services.',
                    features: const ['Browse 500+ verified pros', 'AI-powered diagnosis', 'Live tracking & SOS'],
                    onTap: () {
                      context.read<AppProvider>().setRole(UserRole.buyer);
                      Navigator.pushNamed(context, '/login');
                    },
                  ).animate(delay: 350.ms).fadeIn(duration: 600.ms).slideY(begin: 0.3, end: 0, curve: Curves.easeOut),

                  const SizedBox(height: 16),

                  // Seller card
                  _RoleCard(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF059669), Color(0xFF047857)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    icon: Icons.handyman_rounded,
                    badge: 'For Professionals',
                    title: 'Offer Services',
                    subtitle: 'Manage bookings, track earnings, and grow your service business online.',
                    features: const ['Real-time order management', 'Earnings dashboard', 'Build your reputation'],
                    onTap: () {
                      context.read<AppProvider>().setRole(UserRole.seller);
                      Navigator.pushNamed(context, '/login');
                    },
                  ).animate(delay: 450.ms).fadeIn(duration: 600.ms).slideY(begin: 0.3, end: 0, curve: Curves.easeOut),

                  const SizedBox(height: 32),

                  Center(
                    child: Text(
                      'By continuing you agree to our Terms & Privacy Policy',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: AppColors.textLight.withValues(alpha: 0.8), height: 1.5),
                    ),
                  ).animate(delay: 600.ms).fadeIn(),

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

class _RoleCard extends StatelessWidget {
  final Gradient gradient;
  final IconData icon;
  final String badge;
  final String title;
  final String subtitle;
  final List<String> features;
  final VoidCallback onTap;

  const _RoleCard({
    required this.gradient,
    required this.icon,
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.features,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: (gradient as LinearGradient).colors.first.withValues(alpha: 0.35),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Stack(
          children: [
            // Background decoration
            Positioned(
              right: -20,
              top: -20,
              child: Container(
                width: 130,
                height: 130,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.07),
                ),
              ),
            ),
            Positioned(
              right: 20,
              bottom: -30,
              child: Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.05),
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(badge, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
                    ),
                    const Spacer(),
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(icon, color: Colors.white, size: 24),
                    ),
                  ]),
                  const SizedBox(height: 16),
                  Text(title, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
                  const SizedBox(height: 6),
                  Text(subtitle, style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 13, height: 1.5)),
                  const SizedBox(height: 16),
                  ...features.map((f) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(children: [
                          Container(
                            width: 18,
                            height: 18,
                            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.25), shape: BoxShape.circle),
                            child: const Icon(Icons.check, color: Colors.white, size: 11),
                          ),
                          const SizedBox(width: 8),
                          Text(f, style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 12, fontWeight: FontWeight.w500)),
                        ]),
                      )),
                  const SizedBox(height: 16),
                  Row(children: [
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text('Get Started', style: TextStyle(color: (gradient as LinearGradient).colors.first, fontWeight: FontWeight.w700, fontSize: 13)),
                        const SizedBox(width: 6),
                        Icon(Icons.arrow_forward_rounded, size: 16, color: (gradient as LinearGradient).colors.first),
                      ]),
                    ),
                  ]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
