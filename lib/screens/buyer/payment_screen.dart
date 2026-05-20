import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../providers/app_provider.dart';
import '../../theme/app_theme.dart';
import 'live_tracking_screen.dart';

enum _PayMethod { cod, jazzCash, easyPaisa, card }

class PaymentScreen extends StatefulWidget {
  final ServiceProvider provider;
  final Booking booking;

  const PaymentScreen({super.key, required this.provider, required this.booking});

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  _PayMethod _method = _PayMethod.cod;
  final _mobileCtrl = TextEditingController();
  final _cardNumCtrl = TextEditingController();
  final _expiryCtrl = TextEditingController();
  final _cvvCtrl = TextEditingController();
  bool _processing = false;
  bool _paid = false;

  @override
  void dispose() {
    _mobileCtrl.dispose();
    _cardNumCtrl.dispose();
    _expiryCtrl.dispose();
    _cvvCtrl.dispose();
    super.dispose();
  }

  bool get _canPay {
    if (_method == _PayMethod.cod) return true;
    if (_method == _PayMethod.jazzCash || _method == _PayMethod.easyPaisa) {
      return _mobileCtrl.text.length >= 11;
    }
    if (_method == _PayMethod.card) {
      return _cardNumCtrl.text.replaceAll(' ', '').length == 16 &&
          _expiryCtrl.text.length == 5 &&
          _cvvCtrl.text.length == 3;
    }
    return false;
  }

  Future<void> _pay() async {
    setState(() => _processing = true);
    // Simulated payment delay
    await Future.delayed(Duration(seconds: _method == _PayMethod.cod ? 1 : 3));
    if (!mounted) return;

    context.read<AppProvider>().addBooking(widget.booking);
    setState(() {
      _processing = false;
      _paid = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_paid) return _SuccessScreen(booking: widget.booking, provider: widget.provider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Checkout', style: TextStyle(fontWeight: FontWeight.w700)),
        centerTitle: true,
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _OrderSummary(booking: widget.booking, provider: widget.provider),
                const SizedBox(height: 20),
                const Text('Select Payment Method',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                const SizedBox(height: 12),
                _MethodTile(
                  icon: Icons.delivery_dining_outlined,
                  label: 'Cash on Delivery',
                  subtitle: 'Pay when the job is done',
                  color: AppColors.success,
                  selected: _method == _PayMethod.cod,
                  onTap: () => setState(() { _method = _PayMethod.cod; }),
                ),
                _MethodTile(
                  icon: Icons.phone_android,
                  label: 'JazzCash',
                  subtitle: 'Pay via JazzCash mobile wallet',
                  color: const Color(0xFFD10000),
                  selected: _method == _PayMethod.jazzCash,
                  onTap: () => setState(() { _method = _PayMethod.jazzCash; }),
                ),
                _MethodTile(
                  icon: Icons.phone_android,
                  label: 'EasyPaisa',
                  subtitle: 'Pay via EasyPaisa mobile wallet',
                  color: const Color(0xFF4CAF50),
                  selected: _method == _PayMethod.easyPaisa,
                  onTap: () => setState(() { _method = _PayMethod.easyPaisa; }),
                ),
                _MethodTile(
                  icon: Icons.credit_card_outlined,
                  label: 'Debit / Credit Card',
                  subtitle: 'Visa, Mastercard',
                  color: AppColors.primary,
                  selected: _method == _PayMethod.card,
                  onTap: () => setState(() { _method = _PayMethod.card; }),
                ),
                const SizedBox(height: 16),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: _buildInputSection(),
                ),
              ],
            ),
          ),
          _BottomBar(
            amount: widget.booking.totalAmount,
            currency: widget.booking.currency,
            processing: _processing,
            canPay: _canPay,
            method: _method,
            onPay: _canPay ? _pay : null,
          ),
        ],
      ),
    );
  }

  Widget _buildInputSection() {
    if (_method == _PayMethod.jazzCash || _method == _PayMethod.easyPaisa) {
      final name = _method == _PayMethod.jazzCash ? 'JazzCash' : 'EasyPaisa';
      final color = _method == _PayMethod.jazzCash ? const Color(0xFFD10000) : const Color(0xFF4CAF50);
      return _InputCard(
        key: ValueKey(_method),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$name Mobile Number',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: color)),
          const SizedBox(height: 10),
          TextField(
            controller: _mobileCtrl,
            keyboardType: TextInputType.phone,
            maxLength: 11,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: '03XX-XXXXXXX',
              prefixIcon: const Icon(Icons.phone_outlined),
              counterText: '',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: color.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: color.withValues(alpha: 0.2))),
            child: Row(children: [
              Icon(Icons.info_outline, color: color, size: 16),
              const SizedBox(width: 8),
              Expanded(child: Text(
                'An OTP will be sent to your $name number to confirm payment.',
                style: TextStyle(fontSize: 12, color: color),
              )),
            ]),
          ),
        ]),
      );
    }

    if (_method == _PayMethod.card) {
      return _InputCard(
        key: const ValueKey('card'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Card Details',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.primary)),
          const SizedBox(height: 10),
          TextField(
            controller: _cardNumCtrl,
            keyboardType: TextInputType.number,
            onChanged: (_) => setState(() {}),
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              _CardNumberFormatter(),
            ],
            maxLength: 19,
            decoration: InputDecoration(
              hintText: '0000 0000 0000 0000',
              prefixIcon: const Icon(Icons.credit_card_outlined),
              counterText: '',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _expiryCtrl,
                keyboardType: TextInputType.number,
                maxLength: 5,
                onChanged: (v) {
                  if (v.length == 2 && !v.contains('/')) {
                    _expiryCtrl.text = '$v/';
                    _expiryCtrl.selection = TextSelection.fromPosition(
                        TextPosition(offset: _expiryCtrl.text.length));
                  }
                  setState(() {});
                },
                decoration: InputDecoration(
                  hintText: 'MM/YY',
                  prefixIcon: const Icon(Icons.date_range_outlined),
                  counterText: '',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _cvvCtrl,
                keyboardType: TextInputType.number,
                maxLength: 3,
                obscureText: true,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'CVV',
                  prefixIcon: const Icon(Icons.lock_outline),
                  counterText: '',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ]),
        ]),
      );
    }

    return const SizedBox.shrink(key: ValueKey('cod'));
  }
}

// ─── Widgets ──────────────────────────────────────────────────────────────────

class _OrderSummary extends StatelessWidget {
  final Booking booking;
  final ServiceProvider provider;
  const _OrderSummary({required this.booking, required this.provider});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Order Summary',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
        const Divider(height: 20),
        Row(children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: provider.avatarColor,
            child: Text(provider.initials,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(provider.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
            Text(booking.serviceName,
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                maxLines: 1, overflow: TextOverflow.ellipsis),
          ])),
          Text('${booking.currency} ${booking.totalAmount.toStringAsFixed(0)}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.primary)),
        ]),
        const Divider(height: 20),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('Date', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          Text(
            '${booking.scheduledDate.day}/${booking.scheduledDate.month}/${booking.scheduledDate.year}  '
            '${booking.scheduledDate.hour.toString().padLeft(2, '0')}:${booking.scheduledDate.minute.toString().padLeft(2, '0')}',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ]),
        const SizedBox(height: 6),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('Address', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          Flexible(child: Text(booking.address,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              textAlign: TextAlign.end, maxLines: 1, overflow: TextOverflow.ellipsis)),
        ]),
      ]),
    );
  }
}

class _MethodTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _MethodTile({
    required this.icon, required this.label, required this.subtitle,
    required this.color, required this.selected, required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.06) : AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? color : AppColors.divider, width: selected ? 2 : 1),
        ),
        child: Row(children: [
          Container(
            width: 40, height: 40,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14,
                color: selected ? color : AppColors.textPrimary)),
            Text(subtitle, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
          ])),
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 22, height: 22,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected ? color : Colors.transparent,
              border: Border.all(color: selected ? color : AppColors.divider, width: 2),
            ),
            child: selected ? const Icon(Icons.check, color: Colors.white, size: 14) : null,
          ),
        ]),
      ),
    );
  }
}

class _InputCard extends StatelessWidget {
  final Widget child;
  const _InputCard({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.divider),
    ),
    child: child,
  );
}

class _BottomBar extends StatelessWidget {
  final double amount;
  final String currency;
  final bool processing;
  final bool canPay;
  final _PayMethod method;
  final VoidCallback? onPay;

  const _BottomBar({
    required this.amount, required this.currency, required this.processing,
    required this.canPay, required this.method, required this.onPay,
  });

  String get _label {
    if (processing) return 'Processing...';
    switch (method) {
      case _PayMethod.cod: return 'Confirm Booking (Pay on Arrival)';
      case _PayMethod.jazzCash: return 'Pay via JazzCash';
      case _PayMethod.easyPaisa: return 'Pay via EasyPaisa';
      case _PayMethod.card: return 'Pay Now';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(context).padding.bottom + 12),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('Total Amount', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
          Text('$currency ${amount.toStringAsFixed(0)}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.primary)),
        ]),
        const SizedBox(height: 10),
        ElevatedButton(
          onPressed: processing ? null : onPay,
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(double.infinity, 54),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            backgroundColor: AppColors.primary,
          ),
          child: processing
              ? const SizedBox(
                  width: 22, height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
              : Text(_label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }
}

// ─── Success Screen ────────────────────────────────────────────────────────────

class _SuccessScreen extends StatelessWidget {
  final Booking booking;
  final ServiceProvider provider;
  const _SuccessScreen({required this.booking, required this.provider});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 96, height: 96,
                decoration: const BoxDecoration(color: AppColors.success, shape: BoxShape.circle),
                child: const Icon(Icons.check_rounded, color: Colors.white, size: 54),
              ),
              const SizedBox(height: 24),
              const Text('Booking Confirmed!',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text('Payment received. ${provider.name} will contact you soon.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, color: AppColors.textSecondary, height: 1.5)),
              const SizedBox(height: 32),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface, borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.divider),
                ),
                child: Column(children: [
                  _Row('Booking ID', booking.id.substring(0, 10).toUpperCase()),
                  _Row('Provider', provider.name),
                  _Row('Service', booking.serviceName, flex: true),
                  _Row('Amount', '${booking.currency} ${booking.totalAmount.toStringAsFixed(0)}'),
                  _Row('Status', 'Pending Confirmation'),
                ]),
              ),
              const SizedBox(height: 32),
              ElevatedButton.icon(
                onPressed: () => Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => LiveTrackingScreen(
                    provider: provider, estimatedMinutes: 30, bookingId: booking.id,
                  )),
                ),
                icon: const Icon(Icons.location_on_outlined),
                label: const Text('Track Provider Live'),
                style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 52),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () {
                  Navigator.popUntil(context, (r) => r.isFirst);
                },
                child: const Text('Back to Home'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final String label;
  final String value;
  final bool flex;
  const _Row(this.label, this.value, {this.flex = false});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      if (flex) Flexible(child: Text(value,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          textAlign: TextAlign.end, maxLines: 2, overflow: TextOverflow.ellipsis))
      else Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
    ]),
  );
}

// ─── Card formatter ────────────────────────────────────────────────────────────

class _CardNumberFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue nw) {
    final digits = nw.text.replaceAll(' ', '');
    final buffer = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && i % 4 == 0) buffer.write(' ');
      buffer.write(digits[i]);
    }
    final string = buffer.toString();
    return nw.copyWith(
      text: string,
      selection: TextSelection.collapsed(offset: string.length),
    );
  }
}
