import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../services/supabase_service.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 3200), () async {
      if (!mounted) return;

      // Auto-login if Supabase session is still valid
      if (SupabaseService.isConfigured && SupabaseService.isLoggedIn) {
        final profile = await SupabaseService.getProfile();
        if (!mounted) return;
        final role = profile?['role'] as String? ?? 'buyer';
        final name = profile?['name'] as String? ??
            SupabaseService.currentUser?.email?.split('@').first ??
            'User';
        final email = SupabaseService.currentUser?.email ?? '';
        final provider = context.read<AppProvider>();
        provider.setRole(role == 'seller' ? UserRole.seller : UserRole.buyer);
        await provider.login(name, email);
        if (!mounted) return;
        Navigator.pushReplacementNamed(
          context,
          role == 'seller' ? '/seller-home' : '/buyer-home',
        );
      } else {
        Navigator.pushReplacementNamed(context, '/role-selection');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF1E40AF), Color(0xFF2563EB), Color(0xFF7C3AED)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          children: [
            // Background decorative circles
            Positioned(
              top: -60,
              right: -60,
              child: Container(
                width: 220,
                height: 220,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.06),
                ),
              ).animate().scale(begin: const Offset(0, 0), duration: 1200.ms, curve: Curves.easeOut),
            ),
            Positioned(
              bottom: -80,
              left: -40,
              child: Container(
                width: 280,
                height: 280,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.05),
                ),
              ).animate().scale(begin: const Offset(0, 0), duration: 1400.ms, curve: Curves.easeOut),
            ),
            Positioned(
              top: 100,
              left: -30,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.04),
                ),
              ).animate(delay: 200.ms).scale(begin: const Offset(0, 0), duration: 1000.ms),
            ),

            // Main content
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Logo icon
                  Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.3), width: 1.5),
                    ),
                    child: const Icon(Icons.home_repair_service, color: Colors.white, size: 52),
                  )
                      .animate()
                      .scale(begin: const Offset(0.4, 0.4), duration: 700.ms, curve: Curves.elasticOut)
                      .fadeIn(duration: 400.ms),

                  const SizedBox(height: 24),

                  // App name
                  const Text(
                    'HandyPro',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 38,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  )
                      .animate(delay: 300.ms)
                      .fadeIn(duration: 500.ms)
                      .slideY(begin: 0.3, end: 0, duration: 500.ms, curve: Curves.easeOut),

                  const SizedBox(height: 8),

                  // Tagline
                  Text(
                    'Your Trusted Service Marketplace',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 15),
                  )
                      .animate(delay: 500.ms)
                      .fadeIn(duration: 500.ms)
                      .slideY(begin: 0.2, end: 0, duration: 400.ms),

                  const SizedBox(height: 60),

                  // Loading indicator
                  _PulseDots()
                      .animate(delay: 800.ms)
                      .fadeIn(duration: 400.ms),
                ],
              ),
            ),

            // Bottom branding
            Positioned(
              bottom: 48,
              left: 0,
              right: 0,
              child: Text(
                'Powered by AI · 500+ Verified Pros',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 12),
              )
                  .animate(delay: 1000.ms)
                  .fadeIn(duration: 600.ms),
            ),
          ],
        ),
      ),
    );
  }
}

class _PulseDots extends StatefulWidget {
  @override
  State<_PulseDots> createState() => _PulseDotsState();
}

class _PulseDotsState extends State<_PulseDots> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat();
  }

  @override
  void dispose() {
    _ctrl.stop();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(3, (i) {
        final delay = i * 0.2;
        return AnimatedBuilder(
          animation: _ctrl,
          builder: (_, __) {
            final t = ((_ctrl.value - delay) % 1.0).abs();
            final scale = 0.6 + 0.4 * (t < 0.5 ? 2 * t : 2 * (1 - t));
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.4 + 0.6 * scale),
                shape: BoxShape.circle,
              ),
              transform: Matrix4.diagonal3Values(scale, scale, 1),
              transformAlignment: Alignment.center,
            );
          },
        );
      }),
    );
  }
}
