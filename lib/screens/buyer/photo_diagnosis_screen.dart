import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../data/mock_data.dart';
import '../../services/ai_diagnosis_service.dart';
import '../../theme/app_theme.dart';
import 'ai_agent_screen.dart';
import 'category_providers_screen.dart';

class PhotoDiagnosisScreen extends StatefulWidget {
  const PhotoDiagnosisScreen({super.key});

  @override
  State<PhotoDiagnosisScreen> createState() => _PhotoDiagnosisScreenState();
}

class _PhotoDiagnosisScreenState extends State<PhotoDiagnosisScreen>
    with SingleTickerProviderStateMixin {
  _DiagState _state = _DiagState.idle;
  _DiagResult? _result;
  int _analysisProgress = 0;
  Timer? _progressTimer;
  XFile? _pickedImage;

  late AnimationController _scanController;
  late Animation<double> _scanAnim;

  @override
  void initState() {
    super.initState();
    _scanController =
        AnimationController(vsync: this, duration: const Duration(seconds: 2))
          ..repeat();
    _scanAnim = Tween<double>(begin: 0, end: 1).animate(_scanController);
  }

  @override
  void dispose() {
    _scanController.stop();
    _scanController.dispose();
    _progressTimer?.cancel();
    super.dispose();
  }

  Future<void> _handlePickTap({required bool fromCamera}) async {
    await _pickAndAnalyze(fromCamera: fromCamera);
  }

  Future<void> _pickAndAnalyze({required bool fromCamera}) async {
    final picker = ImagePicker();
    XFile? image;
    try {
      image = fromCamera
          ? await picker.pickImage(
              source: ImageSource.camera, imageQuality: 80, maxWidth: 1280)
          : await picker.pickImage(
              source: ImageSource.gallery, imageQuality: 80, maxWidth: 1280);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Camera error: ${e.toString()}'),
              backgroundColor: AppColors.error),
        );
      }
      return;
    }

    if (image == null || !mounted) return;

    setState(() {
      _pickedImage = image;
      _state = _DiagState.captured;
      _analysisProgress = 0;
    });

    // Brief scan animation, then start AI call
    await Future.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;

    setState(() => _state = _DiagState.analyzing);
    _startProgressAnimation();
    _runAiAnalysis(image.path);
  }

  void _startProgressAnimation() {
    _progressTimer?.cancel();
    _progressTimer =
        Timer.periodic(const Duration(milliseconds: 80), (_) {
      if (!mounted) return;
      setState(() {
        if (_analysisProgress < 88) _analysisProgress++;
      });
    });
  }

  Future<void> _runAiAnalysis(String imagePath) async {
    try {
      final json = await AiDiagnosisService.analyze(imagePath);
      _progressTimer?.cancel();
      if (!mounted) return;
      setState(() => _analysisProgress = 100);
      await Future.delayed(const Duration(milliseconds: 400));
      if (!mounted) return;
      setState(() {
        _result = _DiagResult.fromJson(json);
        _state = _DiagState.result;
      });
    } catch (e) {
      _progressTimer?.cancel();
      if (!mounted) return;
      final msg = e.toString();
      setState(() {
        _state = _DiagState.idle;
        _analysisProgress = 0;
        _pickedImage = null;
      });
      // If auth error, clear key so user can re-enter
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg.replaceFirst('Exception: ', '')),
          backgroundColor: AppColors.error,
          duration: const Duration(seconds: 6),
        ),
      );
    }
  }

  void _reset() => setState(() {
        _state = _DiagState.idle;
        _result = null;
        _analysisProgress = 0;
        _pickedImage = null;
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('AI Problem Diagnosis'),
        actions: [
          if (_state != _DiagState.idle)
            TextButton(onPressed: _reset, child: const Text('Retake')),
        ],
      ),
      body: switch (_state) {
        _DiagState.idle => _IdleView(
            onTakePhoto: () => _handlePickTap(fromCamera: true),
            onUpload: () => _handlePickTap(fromCamera: false),
          ),
        _DiagState.captured => _CapturedView(
            scanAnim: _scanAnim,
            imagePath: _pickedImage!.path,
          ),
        _DiagState.analyzing => _AnalyzingView(progress: _analysisProgress),
        _DiagState.result => _ResultView(
            result: _result!,
            imagePath: _pickedImage?.path,
          ),
      },
    );
  }
}

enum _DiagState { idle, captured, analyzing, result }

// ─── Data Model ──────────────────────────────────────────────────────────────

class _DiagResult {
  final String issue;
  final String severity;
  final Color severityColor;
  final String description;
  final String estimatedCost;
  final String urgency;
  final String categoryId;
  final String categoryName;
  final List<String> tips;

  const _DiagResult({
    required this.issue,
    required this.severity,
    required this.severityColor,
    required this.description,
    required this.estimatedCost,
    required this.urgency,
    required this.categoryId,
    required this.categoryName,
    required this.tips,
  });

  factory _DiagResult.fromJson(Map<String, dynamic> json) {
    final severity = (json['severity'] as String? ?? 'Moderate').trim();
    final severityColor = switch (severity) {
      'Low' => const Color(0xFF10B981),
      'High' => const Color(0xFFEF4444),
      'Critical' => const Color(0xFF7C3AED),
      _ => const Color(0xFFF59E0B),
    };
    final rawTips = json['tips'];
    final tips = (rawTips is List)
        ? rawTips.map((t) => t.toString()).toList()
        : ['Contact a professional', 'Document the damage', 'Avoid DIY if electrical'];

    return _DiagResult(
      issue: json['issue'] as String? ?? 'Unknown Issue',
      severity: severity,
      severityColor: severityColor,
      description: json['description'] as String? ?? '',
      estimatedCost: json['estimatedCost'] as String? ?? 'Contact provider for quote',
      urgency: json['urgency'] as String? ?? 'Assess as soon as possible',
      categoryId: json['categoryId'] as String? ?? 'cleaning',
      categoryName: json['categoryName'] as String? ?? 'General Services',
      tips: tips,
    );
  }
}

// ─── Idle View ───────────────────────────────────────────────────────────────

class _IdleView extends StatelessWidget {
  final VoidCallback onTakePhoto;
  final VoidCallback onUpload;

  const _IdleView({
    required this.onTakePhoto,
    required this.onUpload,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
                colors: [Color(0xFF1A56DB), Color(0xFF7C3AED)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight),
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Column(
            children: [
              Icon(Icons.document_scanner, color: Colors.white, size: 54),
              SizedBox(height: 12),
              Text('AI Problem Scanner',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800)),
              SizedBox(height: 6),
              Text(
                  'Take or upload a photo of your home problem. Groq AI will diagnose the issue and recommend the right professional.',
                  style: TextStyle(
                      color: Colors.white70, fontSize: 13, height: 1.5),
                  textAlign: TextAlign.center),
            ],
          ),
        ),

        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.success.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
          ),
          child: const Row(children: [
            Icon(Icons.check_circle_outline, color: AppColors.success, size: 18),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Groq AI ready — powered by Llama 4 vision',
                style: TextStyle(
                    fontSize: 12,
                    color: AppColors.success,
                    fontWeight: FontWeight.w600),
              ),
            ),
          ]),
        ),

        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: _OptionCard(
                icon: Icons.camera_alt_outlined,
                title: 'Take Photo',
                subtitle: 'Use your camera',
                color: AppColors.primary,
                onTap: onTakePhoto,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: _OptionCard(
                icon: Icons.photo_library_outlined,
                title: 'Upload Photo',
                subtitle: 'From gallery',
                color: const Color(0xFF8B5CF6),
                onTap: onUpload,
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        const Text('What can AI detect?',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        ...const [
          ('Plumbing issues', 'Leaks, burst pipes, water damage',
              Icons.water_drop_outlined, Color(0xFF3B82F6)),
          ('Electrical problems', 'Burn marks, damaged wiring, switches',
              Icons.electrical_services, Color(0xFFF59E0B)),
          ('AC issues', 'No cooling, water dripping, compressor noise',
              Icons.ac_unit, Color(0xFF06B6D4)),
          ('Structural damage', 'Cracks, damp walls, paint peeling',
              Icons.foundation, Color(0xFF92400E)),
          ('Pest infestation', 'Termites, holes, damage patterns',
              Icons.pest_control, Color(0xFFDC2626)),
        ].map((item) => Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border:
                      Border.all(color: AppColors.divider, width: 0.5)),
              child: Row(children: [
                Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                        color: item.$4.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10)),
                    child:
                        Icon(item.$3, color: item.$4, size: 18)),
                const SizedBox(width: 12),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(item.$1,
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 13)),
                  Text(item.$2,
                      style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary)),
                ]),
              ]),
            )),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
              color: const Color(0xFFF0FDF4),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFBBF7D0))),
          child: const Row(children: [
            Icon(Icons.shield_outlined, color: AppColors.success, size: 18),
            SizedBox(width: 8),
            Expanded(
                child: Text(
                    'Photos are sent securely to Groq AI for analysis and are never stored.',
                    style:
                        TextStyle(fontSize: 12, color: AppColors.success))),
          ]),
        ),
      ],
    );
  }
}

class _OptionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _OptionCard(
      {required this.icon,
      required this.title,
      required this.subtitle,
      required this.color,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
            color: color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: 0.3))),
        child: Column(children: [
          Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                  color: color, borderRadius: BorderRadius.circular(14)),
              child: Icon(icon, color: Colors.white, size: 26)),
          const SizedBox(height: 10),
          Text(title,
              style: TextStyle(
                  fontWeight: FontWeight.w700, fontSize: 14, color: color)),
          Text(subtitle,
              style: const TextStyle(
                  fontSize: 11, color: AppColors.textSecondary)),
        ]),
      ),
    );
  }
}

// ─── Captured View (shows real image + scan line) ────────────────────────────

class _CapturedView extends StatelessWidget {
  final Animation<double> scanAnim;
  final String imagePath;

  const _CapturedView(
      {required this.scanAnim, required this.imagePath});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedBuilder(
              animation: scanAnim,
              builder: (_, __) => ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox(
                  width: 300,
                  height: 220,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.file(File(imagePath), fit: BoxFit.cover),
                      // Semi-transparent blue overlay
                      Container(color: AppColors.primary.withValues(alpha: 0.08)),
                      // Animated scan line
                      Positioned(
                        top: scanAnim.value * 210,
                        left: 0,
                        right: 0,
                        child: Container(
                          height: 3,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(colors: [
                              Colors.transparent,
                              AppColors.primary.withValues(alpha: 0.9),
                              Colors.transparent,
                            ]),
                          ),
                        ),
                      ),
                      // Border
                      Container(
                        decoration: BoxDecoration(
                          border:
                              Border.all(color: AppColors.primary, width: 2),
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      // Corner markers
                      ..._corners(),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text('Scanning image...',
                style: TextStyle(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            const Text('Preparing to send to Groq AI',
                style: TextStyle(fontSize: 12, color: AppColors.textLight)),
          ],
        ),
      ),
    );
  }

  List<Widget> _corners() {
    const size = 18.0;
    const thickness = 3.0;
    const color = AppColors.primary;
    Widget corner(AlignmentGeometry align, BorderRadius radius) => Positioned.fill(
          child: Align(
            alignment: align,
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                border: Border(
                  top: align == Alignment.topLeft || align == Alignment.topRight
                      ? const BorderSide(color: color, width: thickness)
                      : BorderSide.none,
                  bottom: align == Alignment.bottomLeft || align == Alignment.bottomRight
                      ? const BorderSide(color: color, width: thickness)
                      : BorderSide.none,
                  left: align == Alignment.topLeft || align == Alignment.bottomLeft
                      ? const BorderSide(color: color, width: thickness)
                      : BorderSide.none,
                  right: align == Alignment.topRight || align == Alignment.bottomRight
                      ? const BorderSide(color: color, width: thickness)
                      : BorderSide.none,
                ),
                borderRadius: radius,
              ),
            ),
          ),
        );
    return [
      corner(Alignment.topLeft, const BorderRadius.only(topLeft: Radius.circular(4))),
      corner(Alignment.topRight, const BorderRadius.only(topRight: Radius.circular(4))),
      corner(Alignment.bottomLeft, const BorderRadius.only(bottomLeft: Radius.circular(4))),
      corner(Alignment.bottomRight, const BorderRadius.only(bottomRight: Radius.circular(4))),
    ];
  }
}

// ─── Analyzing View ───────────────────────────────────────────────────────────

class _AnalyzingView extends StatelessWidget {
  final int progress;
  const _AnalyzingView({required this.progress});

  static const _stages = [
    (0, 'Loading image...', Icons.image_search),
    (15, 'Detecting objects...', Icons.search),
    (35, 'Identifying issue type...', Icons.category_outlined),
    (55, 'Estimating severity...', Icons.bar_chart),
    (70, 'Calculating repair cost...', Icons.attach_money),
    (85, 'Generating AI report...', Icons.description_outlined),
  ];

  String get _currentStage {
    for (int i = _stages.length - 1; i >= 0; i--) {
      if (progress >= _stages[i].$1) return _stages[i].$2;
    }
    return _stages[0].$2;
  }

  IconData get _currentIcon {
    for (int i = _stages.length - 1; i >= 0; i--) {
      if (progress >= _stages[i].$1) return _stages[i].$3;
    }
    return _stages[0].$3;
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 110,
              height: 110,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 90,
                    height: 90,
                    child: CircularProgressIndicator(
                      value: progress / 100,
                      strokeWidth: 7,
                      backgroundColor: AppColors.divider,
                      valueColor:
                          const AlwaysStoppedAnimation(AppColors.primary),
                    ),
                  ),
                  Icon(_currentIcon, color: AppColors.primary, size: 32),
                ],
              ),
            ),
            const SizedBox(height: 28),
            const Text('Groq AI is analyzing',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(_currentStage,
                style: const TextStyle(
                    color: AppColors.textSecondary, fontSize: 14)),
            const SizedBox(height: 20),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: progress / 100,
                minHeight: 8,
                backgroundColor: AppColors.divider,
                valueColor:
                    const AlwaysStoppedAnimation(AppColors.primary),
              ),
            ),
            const SizedBox(height: 8),
            Text('$progress%',
                style: const TextStyle(
                    fontWeight: FontWeight.w700, color: AppColors.primary)),
            const SizedBox(height: 32),
            ...const [
              '🔍 Scanning for visible damage patterns',
              '🤖 Consulting Groq AI vision model',
              '💡 Generating repair recommendations',
            ].map((t) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(children: [
                    Text(t.substring(0, 2),
                        style: const TextStyle(fontSize: 16)),
                    const SizedBox(width: 8),
                    Text(t.substring(2),
                        style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary)),
                  ]),
                )),
          ],
        ),
      ),
    );
  }
}

// ─── Result View ──────────────────────────────────────────────────────────────

class _ResultView extends StatelessWidget {
  final _DiagResult result;
  final String? imagePath;
  const _ResultView({required this.result, this.imagePath});

  @override
  Widget build(BuildContext context) {
    final cat = MockData.categories
        .where((c) => c.id == result.categoryId)
        .firstOrNull;
    final providers = MockData.getProvidersByCategory(result.categoryId);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Show actual photo thumbnail
        if (imagePath != null)
          Container(
            height: 160,
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              image: DecorationImage(
                image: FileImage(File(imagePath!)),
                fit: BoxFit.cover,
              ),
            ),
            child: Stack(
              children: [
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.5),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  bottom: 12,
                  left: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(children: [
                      Icon(Icons.auto_fix_high,
                          color: Colors.white, size: 13),
                      SizedBox(width: 4),
                      Text('AI Analyzed',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600)),
                    ]),
                  ),
                ),
              ],
            ),
          ),

        // Diagnosis card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: result.severityColor.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
                color: result.severityColor.withValues(alpha: 0.3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.auto_fix_high,
                      color: AppColors.primary, size: 18),
                  const SizedBox(width: 6),
                  const Text('Groq AI Diagnosis',
                      style: TextStyle(
                          fontSize: 12,
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600)),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                        color: result.severityColor,
                        borderRadius: BorderRadius.circular(20)),
                    child: Text(result.severity,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(result.issue,
                  style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary)),
              const SizedBox(height: 8),
              Text(result.description,
                  style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                      height: 1.5)),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _InfoCard(
                icon: Icons.attach_money,
                label: 'Estimated Cost',
                value: result.estimatedCost,
                color: AppColors.success,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _InfoCard(
                icon: Icons.timer_outlined,
                label: 'Urgency',
                value: result.urgency,
                color: result.severityColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border:
                  Border.all(color: AppColors.divider, width: 0.5)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(children: [
                Icon(Icons.lightbulb_outline,
                    color: AppColors.secondary, size: 18),
                SizedBox(width: 8),
                Text('Quick Tips While You Wait',
                    style: TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 14)),
              ]),
              const SizedBox(height: 12),
              ...result.tips.asMap().entries.map((e) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                              width: 20,
                              height: 20,
                              decoration: const BoxDecoration(
                                  color: AppColors.secondary,
                                  shape: BoxShape.circle),
                              child: Center(
                                  child: Text('${e.key + 1}',
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700)))),
                          const SizedBox(width: 10),
                          Expanded(
                              child: Text(e.value,
                                  style: const TextStyle(
                                      fontSize: 13,
                                      color: AppColors.textSecondary,
                                      height: 1.4))),
                        ]),
                  )),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            if (cat != null)
              Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                      color: cat.color.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8)),
                  child: Icon(cat.icon, color: cat.color, size: 16)),
            const SizedBox(width: 8),
            Text('Recommended ${result.categoryName} Experts',
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w700)),
          ],
        ),
        const SizedBox(height: 12),
        ...providers.take(3).map((p) => Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border:
                      Border.all(color: AppColors.divider, width: 0.5)),
              child: Row(children: [
                CircleAvatar(
                    radius: 22,
                    backgroundColor: p.avatarColor,
                    child: Text(p.initials,
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 12))),
                const SizedBox(width: 10),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Row(children: [
                        Text(p.name,
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 13)),
                        if (p.isVerified) ...[
                          const SizedBox(width: 4),
                          const Icon(Icons.verified,
                              color: AppColors.verified, size: 14)
                        ],
                      ]),
                      Row(children: [
                        const Icon(Icons.star,
                            color: AppColors.star, size: 12),
                        const SizedBox(width: 2),
                        Text('${p.rating}',
                            style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600)),
                        Text(' · ${p.reviewCount} reviews',
                            style: const TextStyle(
                                fontSize: 10,
                                color: AppColors.textLight)),
                      ]),
                    ])),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(p.formattedRate,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                          fontSize: 12)),
                  Container(
                      margin: const EdgeInsets.only(top: 4),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                          color: p.isOnline
                              ? AppColors.success.withValues(alpha: 0.1)
                              : AppColors.divider,
                          borderRadius: BorderRadius.circular(6)),
                      child: Text(p.isOnline ? 'Online' : 'Offline',
                          style: TextStyle(
                              fontSize: 10,
                              color: p.isOnline
                                  ? AppColors.success
                                  : AppColors.textLight))),
                ]),
              ]),
            )),
        const SizedBox(height: 16),
        ElevatedButton.icon(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => AiAgentScreen(
                initialMessage:
                    'Mujhe ${result.categoryName.toLowerCase()} chahiye. Meray ghar mein "${result.issue}" ki problem hai. Qareeb best professional dhundo.',
              ),
            ),
          ),
          icon: const Icon(Icons.smart_toy_rounded, size: 18),
          label: const Text('Book via AI Agent'),
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(double.infinity, 50),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        const SizedBox(height: 8),
        if (cat != null)
          OutlinedButton.icon(
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => CategoryProvidersScreen(category: cat))),
            icon: const Icon(Icons.search, size: 18),
            label: Text('Browse All ${result.categoryName} Experts'),
            style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 50),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          ),
        const SizedBox(height: 24),
      ],
    );
  }
}

class _InfoCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _InfoCard(
      {required this.icon,
      required this.label,
      required this.value,
      required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: color.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.2))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, color: color, size: 16),
          const SizedBox(width: 4),
          Text(label,
              style: TextStyle(
                  fontSize: 11, color: color, fontWeight: FontWeight.w600))
        ]),
        const SizedBox(height: 6),
        Text(value,
            style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12,
                color: AppColors.textPrimary),
            maxLines: 2,
            overflow: TextOverflow.ellipsis),
      ]),
    );
  }
}
