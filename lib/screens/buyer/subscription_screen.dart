import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key});

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  bool _isYearly = false;
  int? _activePlan;

  final _plans = const [
    _Plan(
      name: 'Basic Care',
      monthlyPrice: 1999,
      yearlyPrice: 19990,
      color: Color(0xFF10B981),
      icon: Icons.home_outlined,
      tagline: 'Essential home maintenance',
      features: [
        _Feature('AC service', '1x per month', true),
        _Feature('Home cleaning', '2x per month', true),
        _Feature('Pest control', '1x per quarter', true),
        _Feature('Priority booking', '24-hour guarantee', true),
        _Feature('Plumbing check', 'Not included', false),
        _Feature('Electrical check', 'Not included', false),
        _Feature('Emergency SOS', 'Not included', false),
      ],
    ),
    _Plan(
      name: 'Standard Care',
      monthlyPrice: 3499,
      yearlyPrice: 34990,
      color: Color(0xFF1A56DB),
      icon: Icons.home_repair_service_outlined,
      tagline: 'Complete home protection',
      isPopular: true,
      features: [
        _Feature('AC service', '2x per month', true),
        _Feature('Home cleaning', '4x per month', true),
        _Feature('Pest control', '1x per month', true),
        _Feature('Priority booking', '4-hour guarantee', true),
        _Feature('Plumbing check', '1x per quarter', true),
        _Feature('Electrical check', '1x per quarter', true),
        _Feature('Emergency SOS', 'Not included', false),
      ],
    ),
    _Plan(
      name: 'Premium Care',
      monthlyPrice: 5999,
      yearlyPrice: 59990,
      color: Color(0xFF7C3AED),
      icon: Icons.workspace_premium_outlined,
      tagline: 'VIP home management',
      features: [
        _Feature('AC service', 'Unlimited', true),
        _Feature('Home cleaning', 'Weekly', true),
        _Feature('Pest control', 'Monthly', true),
        _Feature('Priority booking', '1-hour guarantee', true),
        _Feature('Plumbing check', 'Monthly', true),
        _Feature('Electrical check', 'Monthly', true),
        _Feature('Emergency SOS', '24/7 dedicated team', true),
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Home Care Plans')),
      body: ListView(
        children: [
          _Header(),
          const SizedBox(height: 8),
          _BillingToggle(isYearly: _isYearly, onChanged: (v) => setState(() => _isYearly = v)),
          const SizedBox(height: 16),
          if (_activePlan != null) _ActivePlanBanner(plan: _plans[_activePlan!], isYearly: _isYearly),
          ..._plans.asMap().entries.map((e) => _PlanCard(
            plan: e.value,
            isYearly: _isYearly,
            isActive: _activePlan == e.key,
            onSubscribe: () => _showConfirmDialog(context, e.key, e.value),
          )),
          const SizedBox(height: 16),
          _ComparisonTable(plans: _plans),
          const SizedBox(height: 16),
          _TrustSection(),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  void _showConfirmDialog(BuildContext context, int index, _Plan plan) {
    final price = _isYearly ? plan.yearlyPrice : plan.monthlyPrice;
    final period = _isYearly ? 'year' : 'month';
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Subscribe to ${plan.name}'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: plan.color.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12)),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text(plan.name, style: TextStyle(fontWeight: FontWeight.w700, color: plan.color)),
              Text('PKR $price/$period', style: TextStyle(fontWeight: FontWeight.w800, color: plan.color, fontSize: 16)),
            ]),
          ),
          const SizedBox(height: 12),
          const Text('You will be billed automatically. Cancel anytime from your profile.', style: TextStyle(fontSize: 12, color: AppColors.textSecondary), textAlign: TextAlign.center),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              setState(() => _activePlan = index);
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${plan.name} activated! 🎉'), backgroundColor: plan.color));
            },
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
  }
}

class _Plan {
  final String name;
  final int monthlyPrice;
  final int yearlyPrice;
  final Color color;
  final IconData icon;
  final String tagline;
  final List<_Feature> features;
  final bool isPopular;

  const _Plan({
    required this.name,
    required this.monthlyPrice,
    required this.yearlyPrice,
    required this.color,
    required this.icon,
    required this.tagline,
    required this.features,
    this.isPopular = false,
  });
}

class _Feature {
  final String name;
  final String value;
  final bool included;
  const _Feature(this.name, this.value, this.included);
}

class _Header extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: [Color(0xFF1A56DB), Color(0xFF7C3AED)], begin: Alignment.topLeft, end: Alignment.bottomRight),
      ),
      child: Column(children: [
        const Icon(Icons.workspace_premium, color: Colors.white, size: 48),
        const SizedBox(height: 12),
        const Text('Home Care Plans', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text('Protect your home with regular maintenance. Save up to 40% vs one-time bookings.', style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 13, height: 1.5), textAlign: TextAlign.center),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: ['10,000+ homes protected', '·', '4.9★ satisfaction'].map((t) =>
            Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: Text(t, style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 12, fontWeight: FontWeight.w500)))
          ).toList(),
        ),
      ]),
    );
  }
}

class _BillingToggle extends StatelessWidget {
  final bool isYearly;
  final ValueChanged<bool> onChanged;

  const _BillingToggle({required this.isYearly, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('Monthly', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(width: 12),
          GestureDetector(
            onTap: () => onChanged(!isYearly),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 52,
              height: 28,
              decoration: BoxDecoration(
                color: isYearly ? AppColors.primary : AppColors.divider,
                borderRadius: BorderRadius.circular(14),
              ),
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 200),
                alignment: isYearly ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(margin: const EdgeInsets.all(3), width: 22, height: 22, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle)),
              ),
            ),
          ),
          const SizedBox(width: 12),
          const Text('Yearly', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: AppColors.success, borderRadius: BorderRadius.circular(10)),
            child: const Text('Save 17%', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}

class _ActivePlanBanner extends StatelessWidget {
  final _Plan plan;
  final bool isYearly;

  const _ActivePlanBanner({required this.plan, required this.isYearly});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.success.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.success.withValues(alpha: 0.4)),
      ),
      child: Row(children: [
        const Icon(Icons.check_circle, color: AppColors.success, size: 22),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Active: ${plan.name}', style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.success)),
          Text('Renews on 15 June 2026 · PKR ${isYearly ? plan.yearlyPrice : plan.monthlyPrice}/${isYearly ? 'yr' : 'mo'}', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        ])),
        TextButton(onPressed: () {}, child: const Text('Manage', style: TextStyle(color: AppColors.error, fontSize: 12))),
      ]),
    );
  }
}

class _PlanCard extends StatelessWidget {
  final _Plan plan;
  final bool isYearly;
  final bool isActive;
  final VoidCallback onSubscribe;

  const _PlanCard({required this.plan, required this.isYearly, required this.isActive, required this.onSubscribe});

  @override
  Widget build(BuildContext context) {
    final price = isYearly ? plan.yearlyPrice : plan.monthlyPrice;
    final period = isYearly ? 'yr' : 'mo';

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isActive ? plan.color : plan.isPopular ? plan.color.withValues(alpha: 0.5) : AppColors.divider, width: isActive || plan.isPopular ? 2 : 1),
        boxShadow: plan.isPopular ? [BoxShadow(color: plan.color.withValues(alpha: 0.12), blurRadius: 16, offset: const Offset(0, 4))] : null,
      ),
      child: Column(
        children: [
          if (plan.isPopular)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: BoxDecoration(color: plan.color, borderRadius: const BorderRadius.vertical(top: Radius.circular(18))),
              child: const Text('⭐ Most Popular', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
            ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(width: 44, height: 44, decoration: BoxDecoration(color: plan.color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)), child: Icon(plan.icon, color: plan.color, size: 22)),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(plan.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      Text(plan.tagline, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    ])),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text('PKR $price', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: plan.color)),
                      Text('per $period', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                    ]),
                  ],
                ),
                const SizedBox(height: 16),
                ...plan.features.take(4).map((f) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(children: [
                    Icon(f.included ? Icons.check_circle : Icons.cancel, color: f.included ? AppColors.success : AppColors.textLight, size: 16),
                    const SizedBox(width: 8),
                    Text(f.name, style: TextStyle(fontSize: 13, color: f.included ? AppColors.textPrimary : AppColors.textLight)),
                    const Spacer(),
                    Text(f.value, style: TextStyle(fontSize: 11, color: f.included ? plan.color : AppColors.textLight, fontWeight: f.included ? FontWeight.w600 : FontWeight.normal)),
                  ]),
                )),
                const SizedBox(height: 14),
                isActive
                    ? Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(color: AppColors.success.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.success)),
                        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          const Icon(Icons.check_circle, color: AppColors.success, size: 18),
                          const SizedBox(width: 6),
                          const Text('Active Plan', style: TextStyle(color: AppColors.success, fontWeight: FontWeight.w700)),
                        ]),
                      )
                    : ElevatedButton(
                        onPressed: onSubscribe,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: plan.color,
                          minimumSize: const Size(double.infinity, 48),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: Text('Subscribe · PKR $price/$period', style: const TextStyle(fontWeight: FontWeight.w700)),
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ComparisonTable extends StatelessWidget {
  final List<_Plan> plans;
  const _ComparisonTable({required this.plans});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 16),
          const Text('Full Comparison', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.divider)),
            child: Column(children: [
              _TableHeader(plans: plans),
              ...plans[0].features.asMap().entries.map((e) => _TableRow(feature: e.value.name, values: plans.map((p) => p.features[e.key]).toList(), isEven: e.key.isEven)),
            ]),
          ),
        ],
      ),
    );
  }
}

class _TableHeader extends StatelessWidget {
  final List<_Plan> plans;
  const _TableHeader({required this.plans});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: const BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      child: Row(children: [
        const Expanded(flex: 2, child: Text('Feature', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
        ...plans.map((p) => Expanded(child: Text(p.name.split(' ')[0], textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11, color: p.color)))),
      ]),
    );
  }
}

class _TableRow extends StatelessWidget {
  final String feature;
  final List<_Feature> values;
  final bool isEven;

  const _TableRow({required this.feature, required this.values, required this.isEven});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: isEven ? AppColors.surface : AppColors.background.withValues(alpha: 0.5),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(children: [
        Expanded(flex: 2, child: Text(feature, style: const TextStyle(fontSize: 12))),
        ...values.map((f) => Expanded(child: Icon(f.included ? Icons.check_circle : Icons.remove, color: f.included ? AppColors.success : AppColors.textLight, size: 16))),
      ]),
    );
  }
}

class _TrustSection extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 8),
          const Text('Why Choose HandyPro Plans?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          ...const [
            (Icons.cancel_outlined, 'Cancel Anytime', 'No long-term contracts. Cancel with one tap.'),
            (Icons.verified_user_outlined, 'Vetted Professionals', 'All our pros are background-checked & certified.'),
            (Icons.savings_outlined, 'Save up to 40%', 'Plan members pay up to 40% less per service.'),
            (Icons.support_agent_outlined, 'Priority Support', 'Dedicated support line for plan members.'),
          ].map((item) => Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.divider, width: 0.5)),
            child: Row(children: [
              Container(width: 40, height: 40, decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)), child: Icon(item.$1, color: AppColors.primary, size: 20)),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(item.$2, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                Text(item.$3, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              ])),
            ]),
          )),
        ],
      ),
    );
  }
}
