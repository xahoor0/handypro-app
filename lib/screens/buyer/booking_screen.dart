import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../providers/app_provider.dart';
import '../../theme/app_theme.dart';
import 'payment_screen.dart';

class BookingScreen extends StatefulWidget {
  final ServiceProvider provider;
  const BookingScreen({super.key, required this.provider});

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  int _selectedPackage = 1;
  DateTime? _selectedDate = DateTime.now().add(const Duration(days: 1));
  TimeOfDay? _selectedTime = const TimeOfDay(hour: 10, minute: 0);
  final _addressCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  bool _isUrgent = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final appProvider = Provider.of<AppProvider>(context, listen: false);
      if (appProvider.hasLocation) {
        _addressCtrl.text = appProvider.locationLabel;
      }
    });
  }

  @override
  void dispose() {
    _addressCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  double get _totalAmount {
    final pkg = widget.provider.packages[_selectedPackage];
    return pkg.price + (_isUrgent ? 500 : 0);
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 60)),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.light(primary: AppColors.primary),
        ),
        child: child!,
      ),
    );
    if (date != null) setState(() => _selectedDate = date);
  }

  Future<void> _pickTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 10, minute: 0),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.light(primary: AppColors.primary),
        ),
        child: child!,
      ),
    );
    if (time != null) setState(() => _selectedTime = time);
  }

  void _confirm() {
    if (_selectedDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Please select a date'), backgroundColor: AppColors.error));
      return;
    }
    if (_selectedTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Please select a time'), backgroundColor: AppColors.error));
      return;
    }
    if (_addressCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Please enter your address'), backgroundColor: AppColors.error));
      return;
    }

    final pkg = widget.provider.packages[_selectedPackage];
    final booking = Booking(
      id: 'b${DateTime.now().millisecondsSinceEpoch}',
      providerId: widget.provider.id,
      providerName: widget.provider.name,
      providerInitials: widget.provider.initials,
      providerAvatarColor: widget.provider.avatarColor,
      categoryName: widget.provider.categoryName,
      serviceName: '${pkg.name} - ${pkg.description}',
      scheduledDate: DateTime(
        _selectedDate!.year, _selectedDate!.month, _selectedDate!.day,
        _selectedTime!.hour, _selectedTime!.minute,
      ),
      address: _addressCtrl.text.trim(),
      description: _descCtrl.text.trim(),
      status: BookingStatus.pending,
      totalAmount: _totalAmount,
      currency: widget.provider.currency,
    );

    Navigator.push(context, MaterialPageRoute(
      builder: (_) => PaymentScreen(provider: widget.provider, booking: booking),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final pkgs = widget.provider.packages;
    return Scaffold(
      appBar: AppBar(title: const Text('Book Service')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _ProviderMiniCard(provider: widget.provider),
          const SizedBox(height: 20),
          _SectionTitle('Select Package'),
          const SizedBox(height: 10),
          ...pkgs.asMap().entries.map((e) {
            final selected = _selectedPackage == e.key;
            return GestureDetector(
              onTap: () => setState(() => _selectedPackage = e.key),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: selected
                      ? AppColors.primary.withValues(alpha: 0.05)
                      : AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                      color: selected ? AppColors.primary : AppColors.divider,
                      width: selected ? 2 : 1),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color:
                            selected ? AppColors.primary : Colors.transparent,
                        border: Border.all(
                            color: selected
                                ? AppColors.primary
                                : AppColors.divider,
                            width: 2),
                      ),
                      child: selected
                          ? const Icon(Icons.check,
                              color: Colors.white, size: 14)
                          : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(e.value.name,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 14)),
                          Text(e.value.description,
                              style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary)),
                        ],
                      ),
                    ),
                    Text(
                      'PKR ${e.value.price.toStringAsFixed(0)}',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: selected
                            ? AppColors.primary
                            : AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 20),
          _SectionTitle('Schedule'),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: _pickDate,
                  child: _PickerBox(
                    icon: Icons.calendar_today_outlined,
                    label: 'Date',
                    value: _selectedDate == null
                        ? 'Select date'
                        : '${_selectedDate!.day}/${_selectedDate!.month}/${_selectedDate!.year}',
                    hasValue: _selectedDate != null,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GestureDetector(
                  onTap: _pickTime,
                  child: _PickerBox(
                    icon: Icons.access_time_outlined,
                    label: 'Time',
                    value: _selectedTime == null
                        ? 'Select time'
                        : _selectedTime!.format(context),
                    hasValue: _selectedTime != null,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _SectionTitle('Service Address'),
          const SizedBox(height: 10),
          TextFormField(
            controller: _addressCtrl,
            maxLines: 2,
            decoration: const InputDecoration(
              hintText: 'Enter complete address',
              prefixIcon: Icon(Icons.location_on_outlined),
            ),
          ),
          const SizedBox(height: 20),
          _SectionTitle('Describe the Problem (Optional)'),
          const SizedBox(height: 10),
          TextFormField(
            controller: _descCtrl,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'Describe what needs to be done...',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF7ED),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFFED7AA)),
            ),
            child: Row(
              children: [
                const Icon(Icons.flash_on, color: AppColors.secondary),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Urgent Service (+PKR 500)',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 13)),
                      Text('Provider will arrive within 1-2 hours',
                          style: TextStyle(
                              fontSize: 11, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
                Switch(
                  value: _isUrgent,
                  activeColor: AppColors.secondary,
                  onChanged: (v) => setState(() => _isUrgent = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.divider),
            ),
            child: Column(
              children: [
                _PriceRow('Service Package',
                    'PKR ${pkgs[_selectedPackage].price.toStringAsFixed(0)}'),
                if (_isUrgent) _PriceRow('Urgent Fee', 'PKR 500'),
                const Divider(height: 20),
                _PriceRow('Total', 'PKR ${_totalAmount.toStringAsFixed(0)}',
                    bold: true),
              ],
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _confirm,
            child: const Text('Proceed to Payment'),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _ProviderMiniCard extends StatelessWidget {
  final ServiceProvider provider;
  const _ProviderMiniCard({required this.provider});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 26,
            backgroundColor: provider.avatarColor,
            child: Text(provider.initials,
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(provider.name,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 15)),
                    if (provider.isVerified) ...[
                      const SizedBox(width: 4),
                      const Icon(Icons.verified,
                          color: AppColors.verified, size: 15),
                    ],
                  ],
                ),
                Text(provider.categoryName,
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.textSecondary)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                children: [
                  const Icon(Icons.star, color: AppColors.star, size: 14),
                  const SizedBox(width: 2),
                  Text(provider.rating.toString(),
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 13)),
                ],
              ),
              Text('${provider.reviewCount} reviews',
                  style: const TextStyle(
                      fontSize: 10, color: AppColors.textLight)),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) => Text(text,
      style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary));
}

class _PickerBox extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool hasValue;

  const _PickerBox(
      {required this.icon,
      required this.label,
      required this.value,
      required this.hasValue});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: hasValue
            ? AppColors.primary.withValues(alpha: 0.05)
            : AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border:
            Border.all(color: hasValue ? AppColors.primary : AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 11, color: AppColors.textSecondary)),
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(icon,
                  size: 15,
                  color: hasValue ? AppColors.primary : AppColors.textLight),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  value,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: hasValue ? FontWeight.w600 : FontWeight.normal,
                    color: hasValue ? AppColors.primary : AppColors.textLight,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PriceRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;

  const _PriceRow(this.label, this.value, {this.bold = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 13,
                  color: bold ? AppColors.textPrimary : AppColors.textSecondary,
                  fontWeight: bold ? FontWeight.w700 : FontWeight.normal)),
          Text(value,
              style: TextStyle(
                  fontSize: bold ? 16 : 13,
                  fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                  color: bold ? AppColors.primary : AppColors.textPrimary)),
        ],
      ),
    );
  }
}
