import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../models/models.dart';
import '../../theme/app_theme.dart';

class BeforeAfterProofScreen extends StatefulWidget {
  final Booking booking;
  const BeforeAfterProofScreen({super.key, required this.booking});

  @override
  State<BeforeAfterProofScreen> createState() => _BeforeAfterProofScreenState();
}

class _BeforeAfterProofScreenState extends State<BeforeAfterProofScreen>
    with SingleTickerProviderStateMixin {
  String? _beforeImagePath;
  String? _afterImagePath;
  bool get _beforeUploaded => _beforeImagePath != null;
  bool get _afterUploaded => _afterImagePath != null;
  bool _paymentReleased = false;
  bool _disputed = false;
  int _buyerRating = 0;
  final _reviewCtrl = TextEditingController();
  late AnimationController _checkAnim;
  late Animation<double> _checkScale;

  @override
  void initState() {
    super.initState();
    _checkAnim = AnimationController(vsync: this, duration: const Duration(milliseconds: 400));
    _checkScale = Tween<double>(begin: 0, end: 1).animate(CurvedAnimation(parent: _checkAnim, curve: Curves.elasticOut));
  }

  @override
  void dispose() {
    _checkAnim.dispose();
    _reviewCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickBeforePhoto() async {
    final picker = ImagePicker();
    final source = await _askSource();
    if (source == null) return;
    final file = await picker.pickImage(source: source, imageQuality: 80, maxWidth: 1280);
    if (file == null || !mounted) return;
    setState(() => _beforeImagePath = file.path);
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Before photo uploaded'), backgroundColor: AppColors.success, duration: Duration(seconds: 2)));
  }

  Future<void> _pickAfterPhoto() async {
    if (!_beforeUploaded) return;
    final picker = ImagePicker();
    final source = await _askSource();
    if (source == null) return;
    final file = await picker.pickImage(source: source, imageQuality: 80, maxWidth: 1280);
    if (file == null || !mounted) return;
    setState(() => _afterImagePath = file.path);
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('After photo uploaded'), backgroundColor: AppColors.success, duration: Duration(seconds: 2)));
  }

  Future<ImageSource?> _askSource() async {
    return showModalBottomSheet<ImageSource>(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Choose photo source', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            const SizedBox(height: 8),
            ListTile(leading: const Icon(Icons.camera_alt_outlined), title: const Text('Camera'), onTap: () => Navigator.pop(context, ImageSource.camera)),
            ListTile(leading: const Icon(Icons.photo_library_outlined), title: const Text('Gallery'), onTap: () => Navigator.pop(context, ImageSource.gallery)),
          ]),
        ),
      ),
    );
  }

  void _releasePayment() {
    if (!_afterUploaded) return;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Release Payment?'),
        content: Text('Release PKR ${widget.booking.totalAmount.toStringAsFixed(0)} to ${widget.booking.providerName}?\n\nThis confirms the job is complete and satisfactory.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Not Yet')),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              setState(() { _paymentReleased = true; widget.booking.status = BookingStatus.completed; });
              _checkAnim.forward();
              _showRatingDialog();
            },
            child: const Text('Yes, Release'),
          ),
        ],
      ),
    );
  }

  void _showRatingDialog() {
    Future.delayed(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        builder: (_) => _RatingSheet(
          booking: widget.booking,
          onSubmit: (rating, review) {
            setState(() => _buyerRating = rating);
            Navigator.pop(context);
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Review submitted! Thank you 🎉'), backgroundColor: AppColors.success));
          },
        ),
      );
    });
  }

  void _raiseDispute() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(children: [Icon(Icons.gavel, color: AppColors.error), SizedBox(width: 8), Text('Raise a Dispute')]),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('What is the issue?', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          const SizedBox(height: 10),
          ...['Work not completed properly', 'Property damage caused', 'Materials different from agreed', 'Provider did not arrive', 'Other'].map((r) => ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.radio_button_unchecked, color: AppColors.primary, size: 20),
            title: Text(r, style: const TextStyle(fontSize: 13)),
          )),
          const SizedBox(height: 8),
          TextField(decoration: InputDecoration(hintText: 'Describe the issue...', border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              setState(() => _disputed = true);
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Dispute raised. Our team will review within 24 hours.'), backgroundColor: AppColors.warning));
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Submit Dispute'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Work Proof & Payment'),
        actions: [
          if (!_paymentReleased && !_disputed)
            TextButton.icon(
              onPressed: _raiseDispute,
              icon: const Icon(Icons.gavel, color: AppColors.error, size: 18),
              label: const Text('Dispute', style: TextStyle(color: AppColors.error)),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _BookingInfoCard(booking: widget.booking),
          const SizedBox(height: 20),
          if (_disputed) _DisputeCard(),
          if (_paymentReleased) _PaymentReleasedCard(booking: widget.booking, checkScale: _checkScale),
          if (!_paymentReleased && !_disputed) ...[
            _HowItWorksCard(),
            const SizedBox(height: 20),
          ],
          const Text('Photo Evidence', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _PhotoCard(
                  title: 'Before Work',
                  subtitle: 'Photo before\nwork starts',
                  icon: Icons.camera_rear_outlined,
                  color: AppColors.warning,
                  isUploaded: _beforeUploaded,
                  imagePath: _beforeImagePath,
                  onSimulate: _pickBeforePhoto,
                  simulateLabel: 'Upload Before Photo',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _PhotoCard(
                  title: 'After Work',
                  subtitle: 'Photo after\njob completion',
                  icon: Icons.camera_front_outlined,
                  color: AppColors.success,
                  isUploaded: _afterUploaded,
                  imagePath: _afterImagePath,
                  onSimulate: _beforeUploaded ? _pickAfterPhoto : null,
                  simulateLabel: 'Upload After Photo',
                ),
              ),
            ],
          ),
          if (_beforeUploaded && _afterUploaded) ...[
            const SizedBox(height: 20),
            _ComparisonView(),
          ],
          const SizedBox(height: 20),
          _JobTimeline(booking: widget.booking, beforeUploaded: _beforeUploaded, afterUploaded: _afterUploaded, paymentReleased: _paymentReleased),
          const SizedBox(height: 24),
          if (!_paymentReleased && !_disputed) ...[
            _PaymentSummary(booking: widget.booking),
            const SizedBox(height: 16),
            AnimatedOpacity(
              opacity: _afterUploaded ? 1.0 : 0.5,
              duration: const Duration(milliseconds: 300),
              child: ElevatedButton.icon(
                onPressed: _afterUploaded ? _releasePayment : null,
                icon: const Icon(Icons.lock_open_outlined, size: 20),
                label: Text('Release Payment · PKR ${widget.booking.totalAmount.toStringAsFixed(0)}'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.success,
                  minimumSize: const Size(double.infinity, 56),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(height: 8),
            if (!_afterUploaded)
              const Center(child: Text('Waiting for provider to upload after photo', style: TextStyle(fontSize: 12, color: AppColors.textLight))),
            const SizedBox(height: 8),
            if (_afterUploaded)
              OutlinedButton.icon(
                onPressed: _raiseDispute,
                icon: const Icon(Icons.gavel, size: 18),
                label: const Text('Raise a Dispute'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.error,
                  side: const BorderSide(color: AppColors.error),
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
          ],
          if (_paymentReleased && _buyerRating == 0)
            ElevatedButton.icon(
              onPressed: _showRatingDialog,
              icon: const Icon(Icons.star_outline, size: 18),
              label: const Text('Leave a Review'),
              style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 50)),
            ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _BookingInfoCard extends StatelessWidget {
  final Booking booking;
  const _BookingInfoCard({required this.booking});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.divider, width: 0.5)),
      child: Row(children: [
        CircleAvatar(radius: 24, backgroundColor: booking.providerAvatarColor, child: Text(booking.providerInitials, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14))),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(booking.providerName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          Text(booking.serviceName, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          Text(booking.address, style: const TextStyle(fontSize: 11, color: AppColors.textLight), maxLines: 1, overflow: TextOverflow.ellipsis),
        ])),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('PKR ${booking.totalAmount.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppColors.primary)),
          Container(
            margin: const EdgeInsets.only(top: 4),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: booking.status.color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
            child: Text(booking.status.label, style: TextStyle(fontSize: 10, color: booking.status.color, fontWeight: FontWeight.w600)),
          ),
        ]),
      ]),
    );
  }
}

class _HowItWorksCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFBFDBFE))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Row(children: [
          Icon(Icons.info_outline, color: AppColors.primary, size: 18),
          SizedBox(width: 6),
          Text('How Payment Protection Works', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.primary, fontSize: 13)),
        ]),
        const SizedBox(height: 10),
        ...const [
          '1️⃣  Provider uploads a photo BEFORE starting work',
          '2️⃣  Provider completes the job and uploads AFTER photo',
          '3️⃣  You compare both photos and approve or dispute',
          '4️⃣  Payment is only released when you are satisfied',
        ].map((s) => Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(s, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4)))),
      ]),
    );
  }
}

class _PhotoCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final bool isUploaded;
  final String? imagePath;
  final VoidCallback? onSimulate;
  final String simulateLabel;

  const _PhotoCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.isUploaded,
    this.imagePath,
    required this.onSimulate,
    required this.simulateLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 180,
      decoration: BoxDecoration(
        color: isUploaded ? color.withValues(alpha: 0.05) : AppColors.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isUploaded ? color : AppColors.divider, width: isUploaded ? 2 : 1),
      ),
      child: isUploaded
          ? _UploadedContent(title: title, color: color, imagePath: imagePath)
          : _PendingContent(title: title, subtitle: subtitle, icon: icon, color: color, onSimulate: onSimulate, label: simulateLabel),
    );
  }
}

class _UploadedContent extends StatelessWidget {
  final String title;
  final Color color;
  final String? imagePath;
  const _UploadedContent({required this.title, required this.color, this.imagePath});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Stack(
        children: [
          imagePath != null
              ? Image.file(File(imagePath!), fit: BoxFit.cover, width: double.infinity, height: double.infinity)
              : CustomPaint(painter: _FakePhotoPainter(color: color), child: const SizedBox.expand()),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              color: Colors.black.withValues(alpha: 0.5),
              child: Row(children: [
                Icon(Icons.check_circle, color: color, size: 14),
                const SizedBox(width: 4),
                Text(title, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _PendingContent extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback? onSimulate;
  final String label;

  const _PendingContent({required this.title, required this.subtitle, required this.icon, required this.color, required this.onSimulate, required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(width: 44, height: 44, decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: color, size: 22)),
        const SizedBox(height: 8),
        Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
        const SizedBox(height: 2),
        Text(subtitle, style: const TextStyle(fontSize: 10, color: AppColors.textSecondary), textAlign: TextAlign.center),
        const SizedBox(height: 10),
        if (onSimulate != null)
          GestureDetector(
            onTap: onSimulate,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
              child: Text('Simulate Upload', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600)),
            ),
          )
        else
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: AppColors.divider, borderRadius: BorderRadius.circular(8)),
            child: const Text('Upload before first', style: TextStyle(fontSize: 10, color: AppColors.textLight)),
          ),
      ]),
    );
  }
}

class _FakePhotoPainter extends CustomPainter {
  final Color color;
  _FakePhotoPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()..color = const Color(0xFFE5E7EB);
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), bg);
    final r = Random(color.toARGB32());
    for (int i = 0; i < 8; i++) {
      final rect = Rect.fromLTWH(
        r.nextDouble() * size.width * 0.7,
        r.nextDouble() * size.height * 0.7,
        20 + r.nextDouble() * 60,
        15 + r.nextDouble() * 40,
      );
      canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(4)), Paint()..color = color.withValues(alpha: 0.2 + r.nextDouble() * 0.3));
    }
    final centerX = size.width / 2;
    final centerY = size.height / 2;
    canvas.drawCircle(Offset(centerX, centerY), 30, Paint()..color = color.withValues(alpha: 0.15));
    canvas.drawCircle(Offset(centerX, centerY), 18, Paint()..color = color.withValues(alpha: 0.3));
    final icon = Paint()..color = color..strokeWidth = 2..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(centerX - 6, centerY), Offset(centerX + 6, centerY), icon);
    canvas.drawLine(Offset(centerX, centerY - 6), Offset(centerX, centerY + 6), icon);
  }

  @override
  bool shouldRepaint(_FakePhotoPainter old) => false;
}

class _ComparisonView extends StatefulWidget {
  @override
  State<_ComparisonView> createState() => _ComparisonViewState();
}

class _ComparisonViewState extends State<_ComparisonView> {
  double _sliderPos = 0.5;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Before / After Comparison', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
      const SizedBox(height: 6),
      const Text('Drag the slider to compare', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      const SizedBox(height: 10),
      GestureDetector(
        onHorizontalDragUpdate: (d) {
          final box = context.findRenderObject() as RenderBox?;
          if (box == null) return;
          setState(() => _sliderPos = (_sliderPos + d.delta.dx / box.size.width).clamp(0.05, 0.95));
        },
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            height: 160,
            child: Stack(
              children: [
                CustomPaint(painter: _FakePhotoPainter(color: const Color(0xFFEF4444)), child: const SizedBox.expand()),
                ClipRect(
                  child: Align(
                    alignment: Alignment.centerRight,
                    widthFactor: 1 - _sliderPos,
                    child: CustomPaint(painter: _FakePhotoPainter(color: const Color(0xFF10B981)), child: const SizedBox.expand()),
                  ),
                ),
                Positioned(
                  left: _sliderPos * (MediaQuery.of(context).size.width - 32) - 16,
                  top: 0,
                  bottom: 0,
                  child: Row(children: [
                    Container(width: 2, height: double.infinity, color: Colors.white),
                    Container(
                      width: 32,
                      height: 32,
                      decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 4)]),
                      child: const Icon(Icons.compare_arrows, size: 18, color: AppColors.primary),
                    ),
                  ]),
                ),
                Positioned(top: 8, left: 10, child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(6)), child: const Text('BEFORE', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)))),
                Positioned(top: 8, right: 10, child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(6)), child: const Text('AFTER', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)))),
              ],
            ),
          ),
        ),
      ),
    ]);
  }
}

class _JobTimeline extends StatelessWidget {
  final Booking booking;
  final bool beforeUploaded;
  final bool afterUploaded;
  final bool paymentReleased;

  const _JobTimeline({required this.booking, required this.beforeUploaded, required this.afterUploaded, required this.paymentReleased});

  @override
  Widget build(BuildContext context) {
    final steps = [
      _TimelineStep('Booking Confirmed', '${booking.scheduledDate.day}/${booking.scheduledDate.month}', true),
      _TimelineStep('Before Photo Uploaded', 'Provider uploaded', beforeUploaded),
      _TimelineStep('Work Completed', 'After photo uploaded', afterUploaded),
      _TimelineStep('Payment Released', 'Job approved', paymentReleased),
    ];

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Job Timeline', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.divider, width: 0.5)),
        child: Column(children: steps.asMap().entries.map((e) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Column(children: [
              Container(width: 20, height: 20, decoration: BoxDecoration(color: e.value.done ? AppColors.success : AppColors.divider, shape: BoxShape.circle), child: e.value.done ? const Icon(Icons.check, color: Colors.white, size: 12) : null),
              if (e.key < steps.length - 1) Container(width: 2, height: 24, color: e.value.done ? AppColors.success.withValues(alpha: 0.3) : AppColors.divider),
            ]),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.value.title, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: e.value.done ? AppColors.textPrimary : AppColors.textLight)),
              Text(e.value.subtitle, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
            ])),
          ]),
        )).toList()),
      ),
    ]);
  }
}

class _TimelineStep {
  final String title;
  final String subtitle;
  final bool done;
  const _TimelineStep(this.title, this.subtitle, this.done);
}

class _PaymentSummary extends StatelessWidget {
  final Booking booking;
  const _PaymentSummary({required this.booking});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.divider, width: 0.5)),
      child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('Service', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
          Text(booking.categoryName, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
        ]),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('Package', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
          Flexible(child: Text(booking.serviceName, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500), textAlign: TextAlign.right)),
        ]),
        const Divider(height: 16),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('Total Amount', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          Text('${booking.currency} ${booking.totalAmount.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: AppColors.primary)),
        ]),
        const SizedBox(height: 6),
        const Row(children: [
          Icon(Icons.lock_outline, size: 13, color: AppColors.success),
          SizedBox(width: 4),
          Text('Held securely · Released on your approval only', style: TextStyle(fontSize: 11, color: AppColors.success)),
        ]),
      ]),
    );
  }
}

class _PaymentReleasedCard extends StatelessWidget {
  final Booking booking;
  final Animation<double> checkScale;

  const _PaymentReleasedCard({required this.booking, required this.checkScale});

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: checkScale,
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: AppColors.success.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(18), border: Border.all(color: AppColors.success, width: 2)),
        child: Column(children: [
          const Icon(Icons.check_circle, color: AppColors.success, size: 48),
          const SizedBox(height: 10),
          const Text('Payment Released!', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.success)),
          const SizedBox(height: 4),
          Text('PKR ${booking.totalAmount.toStringAsFixed(0)} has been released to ${booking.providerName}', textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
          const SizedBox(height: 12),
          Text('Thank you for using HandyPro! 🎉', style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
        ]),
      ),
    );
  }
}

class _DisputeCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.error.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.error.withValues(alpha: 0.4))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Row(children: [
          Icon(Icons.gavel, color: AppColors.error, size: 20),
          SizedBox(width: 8),
          Text('Dispute Raised', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.error, fontSize: 15)),
        ]),
        const SizedBox(height: 8),
        const Text('Our team is reviewing your dispute. Payment is on hold until resolved. You will be notified within 24 hours.', style: TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4)),
        const SizedBox(height: 12),
        Row(children: [
          const Icon(Icons.support_agent_outlined, size: 14, color: AppColors.primary),
          const SizedBox(width: 6),
          const Text('Dispute ID: #DIS-20240115', style: TextStyle(fontSize: 12, color: AppColors.primary, fontWeight: FontWeight.w600)),
          const Spacer(),
          TextButton(onPressed: () {}, child: const Text('Contact Support', style: TextStyle(fontSize: 12))),
        ]),
      ]),
    );
  }
}

class _RatingSheet extends StatefulWidget {
  final Booking booking;
  final void Function(int rating, String review) onSubmit;

  const _RatingSheet({required this.booking, required this.onSubmit});

  @override
  State<_RatingSheet> createState() => _RatingSheetState();
}

class _RatingSheetState extends State<_RatingSheet> {
  int _rating = 0;
  final _ctrl = TextEditingController();

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom + 24, top: 24, left: 20, right: 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: AppColors.divider, borderRadius: BorderRadius.circular(2)))),
          const SizedBox(height: 20),
          CircleAvatar(radius: 30, backgroundColor: widget.booking.providerAvatarColor, child: Text(widget.booking.providerInitials, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 18))),
          const SizedBox(height: 12),
          Text('Rate ${widget.booking.providerName}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('How was the ${widget.booking.categoryName} service?', style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
          const SizedBox(height: 20),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: List.generate(5, (i) => GestureDetector(
            onTap: () => setState(() => _rating = i + 1),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Icon(i < _rating ? Icons.star_rounded : Icons.star_outline_rounded, color: i < _rating ? AppColors.star : AppColors.textLight, size: 44),
            ),
          ))),
          const SizedBox(height: 8),
          Text(_ratingLabel, style: TextStyle(fontWeight: FontWeight.w600, color: _rating > 0 ? AppColors.star : AppColors.textLight, fontSize: 14)),
          const SizedBox(height: 16),
          TextField(
            controller: _ctrl,
            maxLines: 3,
            decoration: InputDecoration(hintText: 'Share your experience (optional)...', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: _rating > 0 ? () => widget.onSubmit(_rating, _ctrl.text) : null,
            child: const Text('Submit Review'),
          ),
        ],
      ),
    );
  }

  String get _ratingLabel {
    switch (_rating) {
      case 1: return 'Poor';
      case 2: return 'Fair';
      case 3: return 'Good';
      case 4: return 'Very Good';
      case 5: return 'Excellent!';
      default: return 'Tap a star to rate';
    }
  }
}
