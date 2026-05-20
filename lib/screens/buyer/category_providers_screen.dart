import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/mock_data.dart';
import '../../models/models.dart';
import '../../providers/app_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/provider_card.dart';
import 'provider_profile_screen.dart';

class CategoryProvidersScreen extends StatefulWidget {
  final CategoryModel? category;
  const CategoryProvidersScreen({super.key, this.category});

  @override
  State<CategoryProvidersScreen> createState() => _CategoryProvidersScreenState();
}

class _CategoryProvidersScreenState extends State<CategoryProvidersScreen> {
  List<ServiceProvider> _providers = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadProviders();
      if (!context.read<AppProvider>().hasLocation) {
        _showLocationSheet();
      }
    });
  }

  void _loadProviders() {
    final appProvider = context.read<AppProvider>();
    setState(() {
      _providers = appProvider.getFilteredProviders(categoryId: widget.category?.id);
    });
  }

  void _showLocationSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _LocationDistanceSheet(
        appProvider: context.read<AppProvider>(),
        onApply: _loadProviders,
      ),
    );
  }

  void _showFilterSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _FilterSheet(
        appProvider: context.read<AppProvider>(),
        onApply: _loadProviders,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appProvider = context.watch<AppProvider>();
    final city = appProvider.selectedCity;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.category?.name ?? 'All Services'),
        actions: [
          IconButton(icon: const Icon(Icons.tune), onPressed: _showFilterSheet),
        ],
      ),
      body: Column(
        children: [
          if (widget.category != null)
            _FilterBar(
              appProvider: appProvider,
              category: widget.category!,
              onLocationTap: _showLocationSheet,
              onFilterTap: _showFilterSheet,
            ),
          Expanded(
            child: _providers.isEmpty
                ? (widget.category != null
                    ? _EmptyState(category: widget.category!, onSetLocation: _showLocationSheet)
                    : const Center(child: Text('No providers found', style: TextStyle(color: Color(0xFF6B7280)))))
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _providers.length,
                    itemBuilder: (_, i) => ProviderCard(
                      provider: _providers[i],
                      showDistance: appProvider.hasLocation,
                      userLat: city?.lat,
                      userLng: city?.lng,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => ProviderProfileScreen(provider: _providers[i])),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  final AppProvider appProvider;
  final CategoryModel category;
  final VoidCallback onLocationTap;
  final VoidCallback onFilterTap;

  const _FilterBar({
    required this.appProvider,
    required this.category,
    required this.onLocationTap,
    required this.onFilterTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _FilterChipBtn(
              icon: Icons.location_on_outlined,
              label: appProvider.hasLocation
                  ? '${appProvider.selectedCity?.name ?? appProvider.locationLabel.split(' •').first} · ${appProvider.distanceRadius.toInt()} km'
                  : 'Set Location',
              isActive: appProvider.hasLocation,
              onTap: onLocationTap,
            ),
            const SizedBox(width: 8),
            _FilterChipBtn(
              icon: Icons.attach_money,
              label: appProvider.maxBudget < 50000
                  ? '${appProvider.minBudget.toInt()}–${appProvider.maxBudget.toInt()} PKR'
                  : 'Budget',
              isActive: appProvider.maxBudget < 50000,
              onTap: onFilterTap,
            ),
            const SizedBox(width: 8),
            _FilterChipBtn(
              icon: Icons.sort,
              label: _sortLabel(appProvider.sortBy),
              isActive: appProvider.sortBy != 'rating',
              onTap: onFilterTap,
            ),
            const SizedBox(width: 8),
            _FilterChipBtn(
              icon: Icons.verified_outlined,
              label: 'Verified',
              isActive: false,
              onTap: onFilterTap,
            ),
          ],
        ),
      ),
    );
  }

  String _sortLabel(String sort) {
    switch (sort) {
      case 'price_low':
        return 'Price: Low';
      case 'price_high':
        return 'Price: High';
      case 'distance':
        return 'Nearest';
      default:
        return 'Top Rated';
    }
  }
}

class _FilterChipBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _FilterChipBtn({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: isActive ? AppColors.primary.withValues(alpha: 0.1) : AppColors.background,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isActive ? AppColors.primary : AppColors.divider),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: isActive ? AppColors.primary : AppColors.textSecondary),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: isActive ? AppColors.primary : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final CategoryModel category;
  final VoidCallback onSetLocation;

  const _EmptyState({required this.category, required this.onSetLocation});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: category.color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Icon(category.icon, color: category.color, size: 40),
            ),
            const SizedBox(height: 20),
            const Text(
              'No providers found',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 8),
            const Text(
              'Try setting your location or expanding your search radius to find more professionals.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13, height: 1.5),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: onSetLocation,
              icon: const Icon(Icons.location_on_outlined, size: 18),
              label: const Text('Set Location'),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () {
                context.read<AppProvider>().resetFilters();
                Navigator.pop(context);
              },
              child: const Text('Clear Filters', style: TextStyle(color: AppColors.textSecondary)),
            ),
          ],
        ),
      ),
    );
  }
}

class _LocationDistanceSheet extends StatefulWidget {
  final AppProvider appProvider;
  final VoidCallback onApply;

  const _LocationDistanceSheet({required this.appProvider, required this.onApply});

  @override
  State<_LocationDistanceSheet> createState() => _LocationDistanceSheetState();
}

class _LocationDistanceSheetState extends State<_LocationDistanceSheet> {
  CountryModel? _country;
  CityModel? _city;
  double _radius = 50;

  @override
  void initState() {
    super.initState();
    _country = widget.appProvider.selectedCountry;
    _city = widget.appProvider.selectedCity;
    _radius = widget.appProvider.distanceRadius;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        top: 24,
        left: 20,
        right: 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: AppColors.divider, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Location & Distance',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 20),
          const Text('Country', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          _dropdown<CountryModel>(
            value: _country,
            hint: 'Select country',
            items: MockData.countries.map((c) => DropdownMenuItem(value: c, child: Text('${c.flag} ${c.name}'))).toList(),
            onChanged: (c) => setState(() { _country = c; _city = null; }),
          ),
          const SizedBox(height: 14),
          const Text('City', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          _dropdown<CityModel>(
            value: _city,
            hint: 'Select city',
            items: (_country?.cities ?? []).map((c) => DropdownMenuItem(value: c, child: Text(c.name))).toList(),
            onChanged: (c) => setState(() => _city = c),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Search Radius', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(8)),
                child: Text(
                  '${_radius.toInt()} km',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
                ),
              ),
            ],
          ),
          Slider(
            value: _radius,
            min: 5,
            max: 100,
            divisions: 19,
            activeColor: AppColors.primary,
            label: '${_radius.toInt()} km',
            onChanged: (v) => setState(() => _radius = v),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('5 km', style: TextStyle(fontSize: 11, color: AppColors.textLight)),
              Text('${_radius.toInt()} km selected', style: const TextStyle(fontSize: 11, color: AppColors.primary, fontWeight: FontWeight.w600)),
              const Text('100 km', style: TextStyle(fontSize: 11, color: AppColors.textLight)),
            ],
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _country != null && _city != null
                ? () {
                    widget.appProvider.setLocation(_country!, _city!);
                    widget.appProvider.setDistanceRadius(_radius);
                    widget.onApply();
                    Navigator.pop(context);
                  }
                : null,
            child: const Text('Apply'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () {
              widget.appProvider.resetFilters();
              widget.onApply();
              Navigator.pop(context);
            },
            style: TextButton.styleFrom(minimumSize: const Size(double.infinity, 44)),
            child: const Text('Clear Location Filter', style: TextStyle(color: AppColors.textSecondary)),
          ),
        ],
      ),
    );
  }

  Widget _dropdown<T>({
    required T? value,
    required String hint,
    required List<DropdownMenuItem<T>> items,
    required void Function(T?) onChanged,
  }) {
    return DropdownButtonFormField<T>(
      key: ValueKey(value),
      value: value,
      hint: Text(hint),
      decoration: InputDecoration(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.divider),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.divider),
        ),
      ),
      items: items,
      onChanged: onChanged,
    );
  }
}

class _FilterSheet extends StatefulWidget {
  final AppProvider appProvider;
  final VoidCallback onApply;

  const _FilterSheet({required this.appProvider, required this.onApply});

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late RangeValues _budget;
  late String _sortBy;

  final _sorts = [
    ('rating', 'Top Rated', Icons.star_outlined),
    ('price_low', 'Price: Low to High', Icons.trending_up),
    ('price_high', 'Price: High to Low', Icons.trending_down),
    ('distance', 'Nearest First', Icons.near_me_outlined),
  ];

  @override
  void initState() {
    super.initState();
    _budget = RangeValues(widget.appProvider.minBudget, widget.appProvider.maxBudget.clamp(0, 50000));
    _sortBy = widget.appProvider.sortBy;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom + 24, top: 24, left: 20, right: 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: AppColors.divider, borderRadius: BorderRadius.circular(2)))),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Filters', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
              TextButton(
                onPressed: () {
                  setState(() {
                    _budget = const RangeValues(0, 50000);
                    _sortBy = 'rating';
                  });
                },
                child: const Text('Reset', style: TextStyle(color: AppColors.error)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text('Budget (PKR/hr)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          RangeSlider(
            values: _budget,
            min: 0,
            max: 50000,
            divisions: 50,
            activeColor: AppColors.primary,
            labels: RangeLabels(
              'PKR ${_budget.start.toInt()}',
              'PKR ${_budget.end.toInt()}',
            ),
            onChanged: (v) => setState(() => _budget = v),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('PKR ${_budget.start.toInt()}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              Text('PKR ${_budget.end.toInt()}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ],
          ),
          const SizedBox(height: 20),
          const Text('Sort By', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          ..._sorts.map((s) => GestureDetector(
                onTap: () => setState(() => _sortBy = s.$1),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(children: [
                    Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: _sortBy == s.$1 ? AppColors.primary : AppColors.divider, width: 2),
                        color: _sortBy == s.$1 ? AppColors.primary : Colors.transparent,
                      ),
                      child: _sortBy == s.$1 ? const Icon(Icons.check, color: Colors.white, size: 12) : null,
                    ),
                    const SizedBox(width: 12),
                    Icon(s.$3, size: 18, color: _sortBy == s.$1 ? AppColors.primary : AppColors.textSecondary),
                    const SizedBox(width: 8),
                    Text(s.$2, style: TextStyle(fontSize: 14, color: _sortBy == s.$1 ? AppColors.primary : AppColors.textPrimary, fontWeight: _sortBy == s.$1 ? FontWeight.w600 : FontWeight.normal)),
                  ]),
                ),
              )),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () {
              widget.appProvider.setBudgetRange(_budget.start, _budget.end);
              widget.appProvider.setSortBy(_sortBy);
              widget.onApply();
              Navigator.pop(context);
            },
            child: const Text('Apply Filters'),
          ),
        ],
      ),
    );
  }
}
