import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../../data/mock_data.dart';
import '../../models/models.dart';
import '../../providers/app_provider.dart';
import '../../services/ai_agent_service.dart'
    show AiAgentService, AgentPricing, AgentResponse;
import '../../services/ai_diagnosis_service.dart';
import '../../services/notification_service.dart';
import '../../services/user_memory_service.dart';
import '../../theme/app_theme.dart';
import 'category_providers_screen.dart';
import 'live_tracking_screen.dart';
import 'provider_profile_screen.dart';

class AiAgentScreen extends StatefulWidget {
  final String? initialMessage;
  final VoidCallback? onBack;
  const AiAgentScreen({super.key, this.initialMessage, this.onBack});

  @override
  State<AiAgentScreen> createState() => _AiAgentScreenState();
}

class _AiAgentScreenState extends State<AiAgentScreen>
    with TickerProviderStateMixin {
  final _messages = <_ChatMsg>[];
  final _textCtrl = TextEditingController();
  final _scroll = ScrollController();

  final _speech = SpeechToText();
  final _tts = FlutterTts();

  bool _speechReady = false;
  bool _isRecording = false;
  bool _isThinking = false;
  bool _ttsEnabled = true;
  bool _voiceMode = false; // continuous voice conversation mode
  String _liveTranscript = '';
  String _thinkingMsg = '';

  // Conversation memory — passed to Groq on every call
  final _history = <Map<String, dynamic>>[];
  ServiceProvider? _pendingProvider;
  String? _pendingCategoryId;

  // Rate-limit auto-retry
  Timer? _retryTimer;
  int _retryRemaining = 0;
  String? _pendingRetryText;

  late AnimationController _micPulse;
  late AnimationController _voicePulse;

  // Quick suggestion chips
  static const _suggestions = [
    ('🔧', 'Plumber chahiye'),
    ('⚡', 'Electrician bulao'),
    ('❄️', 'AC Repair'),
    ('🧹', 'Cleaning service'),
    ('💬', 'Kya haal hai?'),
    ('🚨', 'Emergency'),
  ];

  @override
  void initState() {
    super.initState();
    _micPulse = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900))
      ..repeat(reverse: true);
    _voicePulse = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1200))
      ..repeat(reverse: true);
    _initSpeech();
    _initTts();
    WidgetsBinding.instance.addPostFrameCallback((_) => _restoreOrWelcome());
  }

  Future<void> _restoreOrWelcome() async {
    if (!mounted) return;

    // Capture provider before async gap
    final prov = context.read<AppProvider>();

    // Load persistent AI memory
    await UserMemoryService.load();
    if (!mounted) return;
    if (prov.userName.isNotEmpty && prov.userName != 'Guest User') {
      UserMemoryService.setUserName(prov.userName);
    }
    if (prov.selectedCity != null) {
      UserMemoryService.setCity(prov.selectedCity!.name);
    }

    // Trigger proactive smart notifications
    await NotificationService.checkProactiveAlerts(
      bookings: prov.bookings,
      totalBookings: UserMemoryService.totalBookings,
    );

    UserMemoryService.incrementConversation();

    if (prov.aiChatMsgs.isNotEmpty) {
      _history.addAll(prov.aiHistory);
      setState(() => _messages.addAll(prov.aiChatMsgs.map((m) => _ChatMsg(
            isUser: m['isUser'] as bool,
            text: m['text'] as String,
            type: 'message',
          ))));
    } else {
      _addWelcome();
    }
    if (widget.initialMessage != null) {
      Future.delayed(const Duration(milliseconds: 1200), () {
        if (mounted) _sendMessage(widget.initialMessage!);
      });
    }
  }

  void _saveChat() {
    if (!mounted) return;
    final textMsgs = _messages
        .where((m) => m.type == 'message')
        .map((m) => {'isUser': m.isUser, 'text': m.text})
        .toList();
    context.read<AppProvider>().saveAiChat(_history, textMsgs);
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    _micPulse.stop();
    _micPulse.dispose();
    _voicePulse.stop();
    _voicePulse.dispose();
    _textCtrl.dispose();
    _scroll.dispose();
    _speech.cancel();
    _tts.stop();
    super.dispose();
  }

  Future<void> _initSpeech() async {
    _speechReady = await _speech.initialize(
      onStatus: (s) {
        if (s == 'done' || s == 'notListening') {
          if (mounted) setState(() => _isRecording = false);
          if (_liveTranscript.isNotEmpty) _sendMessage(_liveTranscript);
        }
      },
      onError: (e) {
        if (mounted) setState(() => _isRecording = false);
      },
    );
    if (mounted) setState(() {});
  }

  Future<void> _initTts() async {
    await _tts.setLanguage('en-US');
    await _tts.setSpeechRate(0.48);
    await _tts.setVolume(1.0);
    await _tts.setPitch(1.05);
    // Voice mode: auto-listen after AI finishes speaking
    _tts.setCompletionHandler(() {
      if (_voiceMode && mounted && !_isThinking && !_isRecording) {
        Future.delayed(const Duration(milliseconds: 400), () {
          if (_voiceMode && mounted && !_isThinking) _startListening();
        });
      }
    });
  }

  void _toggleVoiceMode() {
    if (!_speechReady) {
      _showSnack('Microphone not available — check permissions.');
      return;
    }
    setState(() => _voiceMode = !_voiceMode);
    if (_voiceMode) {
      _ttsEnabled = true;
      _showSnack('Voice mode ON — boliye, main sun raha hoon! 🎤');
      _startListening();
    } else {
      _speech.stop();
      _tts.stop();
      _showSnack('Voice mode OFF');
    }
  }

  void _addWelcome() {
    Future.delayed(const Duration(milliseconds: 400), () {
      if (!mounted) return;

      // Personalised greeting using memory
      final total = UserMemoryService.totalBookings;
      final lastCat = UserMemoryService.lastBookedCategory;
      String greeting;
      if (total == 0) {
        greeting =
            "Salam! 👋 Main HandyPro AI hoon — aapka personal smart assistant!\n\nMain ye kar sakta hoon:\n🔧 Koi bhi home service dhundna aur book karna\n💬 Kisi bhi topic par baat karna — bilkul Claude / ChatGPT ki tarah\n🎤 Aapki awaaz sunna (mic button tap karein)\n\nKya khayal hai — kuch service chahiye ya koi sawaal?";
      } else if (lastCat != null) {
        greeting =
            "Welcome back! 😊 Pehle aapne $lastCat service li thi — kya wahi chahiye ya kuch naya?\n\nMain hamesha haazir hoon — service book karna ho, ya sirf baat karni ho!";
      } else {
        greeting =
            "Welcome back! 😊 Aapka $total booking record hai hamare paas.\n\nAaj kya madad karoon — nai service, koi sawaal, ya kuch aur?";
      }

      setState(() => _messages.add(_ChatMsg(
            isUser: false,
            text: greeting,
            type: 'message',
          )));
      _speakIfEnabled(
          "Salam! Main HandyPro AI hoon. Kya khayal hai, kuch service chahiye ya koi sawaal?");
    });
  }

  Future<void> _speakIfEnabled(String text) async {
    if (!_ttsEnabled) return;
    await _tts.stop();
    await _tts.speak(text);
  }

  Future<void> _startListening() async {
    if (!_speechReady) {
      _showSnack('Microphone not available. Check permissions.');
      return;
    }
    await _tts.stop();
    setState(() {
      _isRecording = true;
      _liveTranscript = '';
    });
    await _speech.listen(
      onResult: (r) {
        if (mounted) setState(() => _liveTranscript = r.recognizedWords);
      },
      listenFor: const Duration(seconds: 30),
      pauseFor: const Duration(seconds: 3),
      listenOptions:
          SpeechListenOptions(cancelOnError: true, partialResults: true),
    );
  }

  Future<void> _stopListening() async {
    await _speech.stop();
    setState(() => _isRecording = false);
  }

  static List<String> _buildAgentSteps(
      String input, AgentResponse r, int providerCount) {
    final preview = input.length > 24 ? '${input.substring(0, 24)}...' : input;
    final steps = <String>[
      '🔍 Parsed: "$preview"',
    ];
    if (r.categoryId != null) {
      steps.add('🏷️ Service identified: ${r.categoryId}');
    }
    switch (r.type) {
      case 'search':
      case 'fallback':
      case 'reschedule':
        steps.add('📍 Scanned $providerCount nearby providers');
        steps.add('⚖️ Ranked by: rating · distance · availability · price');
        if (r.complexity != 'basic') {
          steps.add('🔧 Complexity: ${r.complexity}');
        }
        if (r.urgency != 'normal') { steps.add('⚡ Urgency: ${r.urgency}'); }
        if (r.pricing != null) {
          steps.add('💰 Estimate: PKR ${r.pricing!.total}');
        }
        steps.add(
            '✅ ${providerCount > 5 ? 5 : providerCount} best matches selected');
      case 'confirm':
        steps.add('⚠️ Confidence: ${r.confidence}% — clarification needed');
        steps.add('❓ Asking follow-up question');
      case 'dispute':
        steps.add('⚠️ Issue type: dispute/complaint detected');
        steps.add('📋 Loaded ${r.disputeOptions.length} resolution options');
        steps.add('✅ Resolution options ready');
      case 'booking_confirm':
        steps.add('📋 Booking reference: ${r.bookingRef ?? "—"}');
        steps.add('📱 SMS notification simulated');
        steps.add('✅ Booking confirmed');
      default:
        steps.add('💬 General query — responding directly');
    }
    return steps;
  }

  void _sendMessage(String text, {bool isRetry = false}) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    if (!isRetry) _textCtrl.clear();

    // ── Intercept special local actions (no Gemini call, no user bubble) ──
    if (trimmed == '🗺️ Track Live') {
      _openLiveTracking();
      return;
    }
    if (trimmed == '✅ Haan, Cancel Karo') {
      _confirmCancelBooking();
      return;
    }
    if (trimmed == '❌ Nahi, Rakhna Hai') {
      setState(() => _messages.add(_ChatMsg(
            isUser: false,
            text: 'Theek hai! Booking active hai. 😊',
            type: 'message',
          )));
      _scrollToBottom();
      _saveChat();
      return;
    }
    // ── Intercept cancel intent locally — expanded to catch all natural phrases ──
    final t = trimmed.toLowerCase();
    final isCancelIntent = t.contains('cancel karo') ||
        t.contains('cancel kar') ||
        t.contains('cancel kard') ||
        t.contains('booking hatao') ||
        t.contains('booking band') ||
        t.contains('booking rok') ||
        (t.contains('cancel') &&
            (t.contains('book') ||
                t.contains('appoint') ||
                t.contains('service') ||
                t.contains('kar')));
    if (isCancelIntent) {
      final appProvider = context.read<AppProvider>();
      final active = appProvider.bookings
          .where((b) =>
              b.status == BookingStatus.confirmed ||
              b.status == BookingStatus.pending)
          .toList();
      setState(() {
        _messages.add(_ChatMsg(isUser: true, text: trimmed, type: 'message'));
        _messages.add(active.isEmpty
            ? _ChatMsg(
                isUser: false,
                text:
                    'Abhi aapki koi active booking nahi hai. Pehle koi service book karein toh cancel kar saktay hain! 😊',
                type: 'message',
              )
            : _ChatMsg(
                isUser: false,
                text:
                    '⚠️ Kya aap yeh booking cancel karna chahte hain?\n\n👷 ${active.first.providerName}\n📋 ${active.first.serviceName}\n📅 ${active.first.scheduledDate.day}/${active.first.scheduledDate.month}/${active.first.scheduledDate.year}\n💰 PKR ${active.first.totalAmount.toStringAsFixed(0)}\n\nCancel karne ke baad yeh undo nahi ho sakta.',
                type: 'message',
                actions: ['✅ Haan, Cancel Karo', '❌ Nahi, Rakhna Hai'],
              ));
      });
      _scrollToBottom();
      _saveChat();
      return;
    }

    setState(() {
      _liveTranscript = '';
      if (!isRetry) {
        _messages.add(_ChatMsg(isUser: true, text: trimmed, type: 'message'));
      }
      _isThinking = true;
      _thinkingMsg = trimmed;
    });
    _scrollToBottom();

    if (!AiDiagnosisService.hasGroqKey) {
      setState(() => _isThinking = false);
      _showApiKeyDialog();
      return;
    }

    try {
      // Detect language from user message and store in memory
      UserMemoryService.detectLanguage(trimmed);

      // Build combined context: live app state + persistent user memory
      final appProvider = context.read<AppProvider>();
      final activeBookings = appProvider.bookings
          .where((b) =>
              b.status == BookingStatus.confirmed ||
              b.status == BookingStatus.pending)
          .toList();
      final allBookings = appProvider.bookings;

      final StringBuffer ctx = StringBuffer();
      // Inject persistent user memory first
      ctx.writeln(UserMemoryService.buildContextString());
      ctx.writeln('');
      // Then live booking state
      ctx.writeln('[LIVE APP STATE]');
      if (activeBookings.isEmpty) {
        ctx.writeln('Active bookings: none');
      } else {
        ctx.writeln('Active bookings (${activeBookings.length}):');
        for (final b in activeBookings) {
          ctx.writeln(
              '  • ${b.serviceName} with ${b.providerName} on ${b.scheduledDate.day}/${b.scheduledDate.month}/${b.scheduledDate.year} at ${b.scheduledDate.hour}:${b.scheduledDate.minute.toString().padLeft(2, '0')}, Ref: ${b.id}, Amount: PKR ${b.totalAmount.toStringAsFixed(0)}, Status: ${b.status.name}');
        }
      }
      ctx.writeln('Total bookings history: ${allBookings.length}');
      if (_pendingCategoryId != null) {
        ctx.writeln('Last searched service: $_pendingCategoryId');
      }
      ctx.writeln('[END APP STATE]');
      ctx.writeln('');
      ctx.writeln(
          'RULE: Use the above data to give accurate, personalised answers. '
          'Never fabricate booking info. '
          'If user wants to cancel, tell them to say "cancel karo" — you cannot cancel directly.');

      final response = await AiAgentService.process(
        trimmed,
        history: List.from(_history),
        appContext: ctx.toString(),
      );
      if (!mounted) return;

      // Update history
      _history.add({
        'role': 'user',
        'parts': [
          {'text': trimmed}
        ]
      });
      _history.add({
        'role': 'model',
        'parts': [
          {'text': response.message}
        ]
      });

      // For general chat responses — just show message, no service widgets
      if (response.type == 'chat' || response.type == 'message') {
        setState(() {
          _isThinking = false;
          _messages.add(_ChatMsg(
            isUser: false,
            text: response.message,
            type: 'message',
          ));
        });
        _speakIfEnabled(response.message);
        _scrollToBottom();
        _saveChat();
        return;
      }

      // Build provider list for search types
      List<ServiceProvider> providers = [];
      if ((response.type == 'search' ||
              response.type == 'fallback' ||
              response.type == 'reschedule') &&
          response.categoryId != null) {
        final appProvider = context.read<AppProvider>();
        providers = MockData.filterProviders(
          categoryId: response.categoryId,
          userLat: appProvider.filterLat ?? appProvider.selectedCity?.lat,
          userLng: appProvider.filterLng ?? appProvider.selectedCity?.lng,
          maxDistanceKm: response.radius > 0 ? response.radius : null,
          complexity: response.complexity,
          urgency: response.urgency,
        );
        _pendingCategoryId = response.categoryId;
        if (providers.isNotEmpty) _pendingProvider = providers.first;
      }

      // Handle booking confirmation — create actual booking
      if (response.type == 'booking_confirm') {
        _createBookingFromAgent(response);
      }

      final expandKm = (response.radius * 2).toInt();
      final gSteps = _buildAgentSteps(trimmed, response, providers.length);
      setState(() {
        _isThinking = false;
        _messages.add(_ChatMsg(
          isUser: false,
          text: response.message,
          type: response.type,
          providers: providers.take(5).toList(),
          categoryId: response.categoryId,
          radius: response.radius,
          confidence: response.confidence,
          confirmationQuestion:
              response.confidence < 75 ? response.confirmationQuestion : null,
          complexity: response.complexity,
          urgency: response.urgency,
          suggestedSlots: response.suggestedSlots,
          pricing: response.pricing,
          disputeOptions: response.disputeOptions,
          bookingRef: response.bookingRef,
          fallbackSuggestion: response.fallbackSuggestion,
          agentSteps: gSteps,
          actions: response.type == 'search'
              ? [
                  '📍 Nearest first',
                  '⭐ Highest rated',
                  '💰 Budget options',
                  '🔍 Expand to $expandKm km',
                  '🕐 On-time only',
                ]
              : [],
        ));
      });
      _speakIfEnabled(response.message);
    } catch (e) {
      if (!mounted) return;
      final raw = e.toString().replaceFirst('Exception: ', '');
      final isRateLimit = e.toString().contains('RateLimit') ||
          raw.contains('429') ||
          raw.contains('quota');
      final isKeyError = !isRateLimit &&
          (raw.contains('Invalid') ||
              raw.contains('403') ||
              raw.contains('401') ||
              raw.contains('API key') ||
              raw.contains('PERMISSION_DENIED') ||
              raw.contains('no_key'));
      if (isRateLimit) {
        setState(() => _isThinking = false);
        _startRetryCountdown(trimmed);
      } else if (isKeyError) {
        await AiDiagnosisService.setGroqKey('');
        setState(() {
          _isThinking = false;
          _messages.add(_ChatMsg(
            isUser: false,
            text:
                '🔑 Groq API key invalid ya expire ho gayi.\n\nKey icon (upar right) tap kar ke nai key enter karein.\n\nconsole.groq.com se free key milti hai.',
            type: 'error',
          ));
        });
      } else {
        setState(() {
          _isThinking = false;
          _messages
              .add(_ChatMsg(isUser: false, text: 'Error: $raw', type: 'error'));
        });
      }
    }
    _scrollToBottom();
    _saveChat();
  }

  // ── Rate-limit auto-retry with countdown ────────────────────────────────────
  void _startRetryCountdown(String originalMessage, {int seconds = 20}) {
    _pendingRetryText = originalMessage;
    _retryRemaining = seconds;
    _retryTimer?.cancel();
    _retryTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => _retryRemaining--);
      if (_retryRemaining <= 0) {
        t.cancel();
        final text = _pendingRetryText;
        _pendingRetryText = null;
        if (text != null && mounted) _sendMessage(text, isRetry: true);
      }
    });
  }

  // ── Create real booking when agent confirms ──────────────────────────────────
  void _createBookingFromAgent(AgentResponse response) {
    final appProvider = context.read<AppProvider>();
    final catId = response.categoryId ?? _pendingCategoryId;
    final provider = _pendingProvider ??
        (catId != null
            ? MockData.filterProviders(categoryId: catId).firstOrNull
            : null);
    if (provider == null) return;

    final ref = response.bookingRef ??
        'HP-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
    final slot = response.suggestedSlots.firstOrNull ?? '';
    final scheduledDate = _parseSlotToDate(slot);

    final booking = Booking(
      id: ref,
      providerId: provider.id,
      providerName: provider.name,
      providerInitials: provider.initials,
      providerAvatarColor: provider.avatarColor,
      categoryName: provider.categoryName,
      serviceName: provider.skills.firstOrNull ?? provider.categoryName,
      scheduledDate: scheduledDate,
      address: appProvider.locationLabel,
      description: 'Booked via AI Agent',
      status: BookingStatus.confirmed,
      totalAmount: response.pricing?.total.toDouble() ?? provider.hourlyRate,
      currency: 'PKR',
    );
    appProvider.addBooking(booking);
    // Record to persistent AI memory so future sessions are personalised
    UserMemoryService.recordBooking(booking);
    _pendingProvider = null;
  }

  // ── Parse slot string to DateTime ────────────────────────────────────────────
  DateTime _parseSlotToDate(String slot) {
    final now = DateTime.now();
    final s = slot.toLowerCase();
    if (s.contains('tomorrow')) {
      final base = now.add(const Duration(days: 1));
      if (s.contains('9am') || s.contains('9 am')) {
        return DateTime(base.year, base.month, base.day, 9);
      }
      if (s.contains('11am') || s.contains('11 am')) {
        return DateTime(base.year, base.month, base.day, 11);
      }
      if (s.contains('2pm') || s.contains('2 pm')) {
        return DateTime(base.year, base.month, base.day, 14);
      }
      return DateTime(base.year, base.month, base.day, 10);
    }
    if (s.contains('today')) {
      if (s.contains('3pm') || s.contains('3 pm')) {
        return DateTime(now.year, now.month, now.day, 15);
      }
      if (s.contains('5pm') || s.contains('5 pm')) {
        return DateTime(now.year, now.month, now.day, 17);
      }
      return DateTime(now.year, now.month, now.day, now.hour + 2);
    }
    if (s.contains('within 1 hour') || s.contains('within 2 hours')) {
      return now.add(const Duration(hours: 1));
    }
    return now.add(const Duration(hours: 3));
  }

  // ── Cancel most recent active booking ───────────────────────────────────────
  void _confirmCancelBooking() {
    final appProvider = context.read<AppProvider>();
    final active = appProvider.bookings
        .where((b) =>
            b.status == BookingStatus.confirmed ||
            b.status == BookingStatus.pending)
        .toList();
    if (active.isEmpty) {
      setState(() => _messages.add(_ChatMsg(
            isUser: false,
            text: 'Koi active booking nahi mili cancel karne ke liye.',
            type: 'message',
          )));
      _scrollToBottom();
      return;
    }
    final booking = active.first;
    appProvider.updateBookingStatus(booking.id, BookingStatus.cancelled);
    // Do NOT call refreshBookings() here — it causes a race condition where
    // Supabase (not yet updated) overwrites the local cancelled status.
    _history.add({
      'role': 'user',
      'parts': [
        {'text': '✅ Haan, Cancel Karo'}
      ]
    });
    _history.add({
      'role': 'model',
      'parts': [
        {'text': 'Booking cancel ho gayi. Booking ID: ${booking.id}'}
      ]
    });
    setState(() => _messages.add(_ChatMsg(
          isUser: false,
          text:
              '✅ Booking cancel ho gayi!\n\n👷 Provider: ${booking.providerName}\n📋 Service: ${booking.serviceName}\n🔖 Ref: ${booking.id}\n\nBookings tab mein "History" section mein dekh saktay hain. Koi aur kaam ho toh batayein! 😊',
          type: 'message',
        )));
    _scrollToBottom();
    _saveChat();
  }

  // ── Open live tracking for latest booking ────────────────────────────────────
  void _openLiveTracking() {
    final appProvider = context.read<AppProvider>();
    final booking = appProvider.bookings.firstOrNull;
    final catId = _pendingCategoryId ??
        booking?.categoryName.toLowerCase().replaceAll(' ', '_');
    ServiceProvider? provider = _pendingProvider;
    if (provider == null && catId != null) {
      provider = MockData.filterProviders(categoryId: catId).firstOrNull;
    }
    if (provider == null && MockData.providers.isNotEmpty) {
      provider = MockData.providers.first;
    }
    if (provider == null) {
      _showSnack('No active booking to track.');
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LiveTrackingScreen(
          provider: provider!,
          estimatedMinutes: 15,
          bookingId: booking?.id,
        ),
      ),
    );
  }

  // ── Select provider for in-chat booking ──────────────────────────────────────
  void _selectProviderForBooking(ServiceProvider p) {
    _pendingProvider = p;
    _sendMessage('${p.name} ke saath ${p.categoryName} book karo confirm');
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 150), () {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      }
    });
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _showApiKeyDialog() async {
    final ctrl = TextEditingController(text: AiDiagnosisService.groqKey);
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(children: [
          Icon(Icons.vpn_key, color: AppColors.primary),
          SizedBox(width: 8),
          Text('Groq API Key'),
        ]),
        content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'AI agent ke liye free Groq key chahiye.\n\n1. console.groq.com pe jayen\n2. Sign up (free, no card)\n3. API Keys → Create Key\n4. gsk_ se start hogi',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: ctrl,
                decoration: InputDecoration(
                  hintText: 'gsk_...',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                  prefixIcon: const Icon(Icons.key_outlined),
                ),
              ),
            ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              if (ctrl.text.trim().isNotEmpty) {
                AiDiagnosisService.setGroqKey(ctrl.text.trim());
                Navigator.pop(ctx);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: _buildAppBar(),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              itemCount: _messages.length + (_isThinking ? 1 : 0),
              itemBuilder: (ctx, i) {
                if (i == _messages.length) return _ThinkingBubble(userMessage: _thinkingMsg);
                final msg = _messages[i];
                return msg.isUser
                    ? _UserBubble(msg: msg)
                    : _AiBubble(
                        msg: msg,
                        onBookTap: _navigateToProvider,
                        onBookInChatTap: _selectProviderForBooking,
                        onViewAllTap: _viewAllProviders,
                        onActionTap: _sendMessage,
                      );
              },
            ),
          ),
          // Live voice recording panel
          if (_isRecording)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(16),
                border:
                    Border.all(color: AppColors.error.withValues(alpha: 0.25)),
              ),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      _VoiceWaveform(pulse: _micPulse),
                      const SizedBox(width: 10),
                      const Text('Listening...',
                          style: TextStyle(
                              fontSize: 12,
                              color: AppColors.error,
                              fontWeight: FontWeight.w600)),
                    ]),
                    if (_liveTranscript.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(_liveTranscript,
                          style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textPrimary,
                              fontStyle: FontStyle.italic,
                              height: 1.4)),
                    ],
                  ]),
            ),
          // Rate-limit retry countdown banner
          if (_retryRemaining > 0)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.secondary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                    color: AppColors.secondary.withValues(alpha: 0.3)),
              ),
              child: Row(children: [
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    value: _retryRemaining / 20,
                    strokeWidth: 2.5,
                    valueColor:
                        const AlwaysStoppedAnimation(AppColors.secondary),
                    backgroundColor:
                        AppColors.secondary.withValues(alpha: 0.15),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Rate limit — auto-retrying in ${_retryRemaining}s...',
                    style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.secondary,
                        fontWeight: FontWeight.w600),
                  ),
                ),
                GestureDetector(
                  onTap: () {
                    _retryTimer?.cancel();
                    setState(() => _retryRemaining = 0);
                    if (_pendingRetryText != null) {
                      final t = _pendingRetryText!;
                      _pendingRetryText = null;
                      _sendMessage(t, isRetry: true);
                    }
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.secondary,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text('Retry Now',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700)),
                  ),
                ),
              ]),
            ),
          // Voice mode active banner
          if (_voiceMode)
            AnimatedBuilder(
              animation: _voicePulse,
              builder: (_, __) => Container(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: Color.lerp(
                    AppColors.primary.withValues(alpha: 0.08),
                    AppColors.accent.withValues(alpha: 0.14),
                    _voicePulse.value,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppColors.primary.withValues(
                        alpha: 0.25 + 0.2 * _voicePulse.value),
                  ),
                ),
                child: Row(children: [
                  Icon(Icons.surround_sound_rounded,
                      color: AppColors.primary, size: 18),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Voice mode ON — boliye, main sun raha hoon',
                      style: TextStyle(
                          fontSize: 12,
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600),
                    ),
                  ),
                  GestureDetector(
                    onTap: _toggleVoiceMode,
                    child: const Icon(Icons.close_rounded,
                        size: 16, color: AppColors.primary),
                  ),
                ]),
              ),
            ),
          // Quick suggestions (show only when no messages or first msg)
          if (_messages.length <= 1 && !_isThinking)
            _QuickSuggestions(suggestions: _suggestions, onTap: _sendMessage),
          _InputBar(
            ctrl: _textCtrl,
            isRecording: _isRecording,
            micPulse: _micPulse,
            speechReady: _speechReady,
            onSend: () => _sendMessage(_textCtrl.text),
            onMicStart: _startListening,
            onMicStop: _stopListening,
          ),
        ],
      ),
    );
  }

  AppBar _buildAppBar() {
    return AppBar(
      leadingWidth: widget.onBack != null ? 48 : 56,
      leading: widget.onBack != null
          ? IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded),
              onPressed: widget.onBack,
              tooltip: 'Back to Home',
            )
          : Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                      colors: [AppColors.primary, AppColors.accent]),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.smart_toy_rounded,
                    color: Colors.white, size: 22),
              ),
            ),
      title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('HandyPro AI',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        Row(children: [
          Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                  color: _voiceMode ? AppColors.accent : AppColors.success,
                  shape: BoxShape.circle)),
          const SizedBox(width: 5),
          Text(_voiceMode ? 'Voice Mode · Listening' : 'Online · Any language',
              style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w400)),
        ]),
      ]),
      actions: [
        // Voice conversation mode toggle
        IconButton(
          icon: Icon(
            _voiceMode ? Icons.mic_rounded : Icons.mic_none_rounded,
            color: _voiceMode ? AppColors.accent : AppColors.textSecondary,
          ),
          tooltip: _voiceMode ? 'Voice Mode ON (tap to stop)' : 'Start Voice Mode',
          onPressed: _toggleVoiceMode,
        ),
        IconButton(
          icon: Icon(
              _ttsEnabled ? Icons.volume_up_rounded : Icons.volume_off_rounded,
              color: _ttsEnabled ? AppColors.primary : AppColors.textLight),
          tooltip: _ttsEnabled ? 'Voice On' : 'Voice Off',
          onPressed: () async {
            setState(() => _ttsEnabled = !_ttsEnabled);
            if (!_ttsEnabled) await _tts.stop();
          },
        ),
        IconButton(
          icon: const Icon(Icons.delete_sweep_rounded, size: 20),
          tooltip: 'Clear Chat',
          onPressed: _messages.isEmpty ? null : _confirmClearChat,
        ),
        IconButton(
          icon: Icon(
              AiDiagnosisService.hasGroqKey
                  ? Icons.key_rounded
                  : Icons.key_off_rounded,
              color: AiDiagnosisService.hasGroqKey
                  ? AppColors.success
                  : AppColors.error,
              size: 20),
          onPressed: _showApiKeyDialog,
        ),
      ],
    );
  }

  void _confirmClearChat() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Clear Chat?'),
        content: const Text(
            'Sara conversation delete ho jayega. Kya aap sure hain?',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _tts.stop();
              _retryTimer?.cancel();
              setState(() {
                _messages.clear();
                _history.clear();
                _pendingProvider = null;
                _pendingCategoryId = null;
                _retryRemaining = 0;
                _pendingRetryText = null;
              });
              context.read<AppProvider>().saveAiChat([], []);
              _addWelcome();
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
  }

  void _navigateToProvider(ServiceProvider p) {
    Navigator.push(context,
        MaterialPageRoute(builder: (_) => ProviderProfileScreen(provider: p)));
  }

  void _viewAllProviders(String? categoryId) {
    if (categoryId == null) return;
    final cat =
        MockData.categories.where((c) => c.id == categoryId).firstOrNull;
    if (cat == null) return;
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => CategoryProvidersScreen(category: cat)));
  }
}

// ─── Chat Message Model ────────────────────────────────────────────────────────

class _ChatMsg {
  final bool isUser;
  final String text;
  final String type;
  final List<ServiceProvider> providers;
  final String? categoryId;
  final double radius;
  final List<String> actions;
  final int confidence;
  final String? confirmationQuestion;
  final String complexity;
  final String urgency;
  final List<String> suggestedSlots;
  final AgentPricing? pricing;
  final List<String> disputeOptions;
  final String? bookingRef;
  final String? fallbackSuggestion;
  final DateTime time;

  final List<String> agentSteps;

  _ChatMsg({
    required this.isUser,
    required this.text,
    required this.type,
    this.providers = const [],
    this.categoryId,
    this.radius = 15,
    this.actions = const [],
    this.confidence = 100,
    this.confirmationQuestion,
    this.complexity = 'basic',
    this.urgency = 'normal',
    this.suggestedSlots = const [],
    this.pricing,
    this.disputeOptions = const [],
    this.bookingRef,
    this.fallbackSuggestion,
    this.agentSteps = const [],
  }) : time = DateTime.now();
}

// ─── User Bubble ──────────────────────────────────────────────────────────────

class _UserBubble extends StatelessWidget {
  final _ChatMsg msg;
  const _UserBubble({required this.msg});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12, left: 60),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
              colors: [AppColors.primary, AppColors.primaryDark]),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(18),
            topRight: Radius.circular(18),
            bottomLeft: Radius.circular(18),
            bottomRight: Radius.circular(4),
          ),
          boxShadow: [
            BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.3),
                blurRadius: 10,
                offset: const Offset(0, 3))
          ],
        ),
        child: Text(msg.text,
            style: const TextStyle(
                color: Colors.white, fontSize: 14, height: 1.4)),
      ),
    ).animate().fadeIn(duration: 300.ms).slideX(begin: 0.2, end: 0);
  }
}

// ─── AI Bubble ────────────────────────────────────────────────────────────────

class _AiBubble extends StatelessWidget {
  final _ChatMsg msg;
  final void Function(ServiceProvider) onBookTap;
  final void Function(ServiceProvider) onBookInChatTap;
  final void Function(String?) onViewAllTap;
  final void Function(String) onActionTap;

  const _AiBubble({
    required this.msg,
    required this.onBookTap,
    required this.onBookInChatTap,
    required this.onViewAllTap,
    required this.onActionTap,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Container(
              width: 32,
              height: 32,
              margin: const EdgeInsets.only(right: 8, bottom: 4),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                    colors: [AppColors.primary, AppColors.accent]),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.smart_toy_rounded,
                  color: Colors.white, size: 18),
            ),
            Flexible(
              child: Container(
                margin: const EdgeInsets.only(bottom: 4, right: 60),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: msg.type == 'error'
                      ? AppColors.error.withValues(alpha: 0.08)
                      : AppColors.surface,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(4),
                    topRight: Radius.circular(18),
                    bottomLeft: Radius.circular(18),
                    bottomRight: Radius.circular(18),
                  ),
                  boxShadow: AppColors.softShadow,
                  border: msg.type == 'error'
                      ? Border.all(
                          color: AppColors.error.withValues(alpha: 0.2))
                      : null,
                ),
                child: Text(msg.text,
                    style: TextStyle(
                        color: msg.type == 'error'
                            ? AppColors.error
                            : AppColors.textPrimary,
                        fontSize: 14,
                        height: 1.5)),
              ),
            ),
          ]),

          // ── Agent trace (collapsible step log)
          if (msg.agentSteps.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 40, bottom: 2),
              child: _AgentTrace(steps: msg.agentSteps),
            ),

          // ── Confidence bar
          if (msg.confidence < 90 &&
              !msg.isUser &&
              msg.type != 'message' &&
              msg.type != 'error')
            Padding(
              padding:
                  const EdgeInsets.only(left: 40, right: 8, bottom: 6, top: 2),
              child: _ConfidenceBar(confidence: msg.confidence),
            ),

          // ── Confirmation question
          if (msg.confirmationQuestion != null)
            Padding(
              padding: const EdgeInsets.only(left: 40, bottom: 8),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.secondary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: AppColors.secondary.withValues(alpha: 0.3)),
                ),
                child: Row(children: [
                  const Icon(Icons.help_outline_rounded,
                      color: AppColors.secondary, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                      child: Text(msg.confirmationQuestion!,
                          style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textPrimary,
                              height: 1.4))),
                ]),
              ),
            ),

          // ── Complexity + urgency badges
          if ((msg.type == 'search' || msg.type == 'fallback') &&
                  msg.complexity != 'basic' ||
              msg.urgency != 'normal')
            Padding(
              padding: const EdgeInsets.only(left: 40, bottom: 6),
              child: Row(children: [
                if (msg.complexity != 'basic')
                  _Badge(
                    label:
                        '${msg.complexity[0].toUpperCase()}${msg.complexity.substring(1)} job',
                    color: msg.complexity == 'complex'
                        ? AppColors.error
                        : AppColors.secondary,
                    icon: Icons.build_outlined,
                  ),
                if (msg.urgency != 'normal') ...[
                  const SizedBox(width: 6),
                  _Badge(
                    label: msg.urgency == 'emergency'
                        ? '🚨 Emergency'
                        : '⚡ Urgent',
                    color: msg.urgency == 'emergency'
                        ? AppColors.error
                        : AppColors.secondary,
                    icon: Icons.flash_on_rounded,
                  ),
                ],
              ]),
            ),

          // ── Provider search results
          if ((msg.type == 'search' || msg.type == 'reschedule') &&
              msg.providers.isNotEmpty) ...[
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(left: 40),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                            color: AppColors.success.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8)),
                        child: Text(
                          '${msg.providers.length} matched · ${msg.radius.toInt()} km · 6-factor ranking',
                          style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.success,
                              fontWeight: FontWeight.w600),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    ...msg.providers.map((p) => _ProviderResultCard(
                          provider: p,
                          onTap: () => onBookTap(p),
                          onBookInChat: () => onBookInChatTap(p),
                        )),
                    if (msg.categoryId != null)
                      GestureDetector(
                        onTap: () => onViewAllTap(msg.categoryId),
                        child: Container(
                          margin: const EdgeInsets.only(top: 4, bottom: 8),
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          decoration: BoxDecoration(
                            border: Border.all(
                                color:
                                    AppColors.primary.withValues(alpha: 0.4)),
                            borderRadius: BorderRadius.circular(12),
                            color: AppColors.primaryLight,
                          ),
                          child: const Center(
                              child: Text('View All Providers →',
                                  style: TextStyle(
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13))),
                        ),
                      ),
                  ]),
            ),
          ],

          if ((msg.type == 'search' || msg.type == 'fallback') &&
              msg.providers.isEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 40, bottom: 8, top: 4),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                    color: AppColors.warning.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10)),
                child: Text(
                    msg.fallbackSuggestion ??
                        'No providers found. Try expanding radius.',
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.warning)),
              ),
            ),

          // ── Suggested time slots
          if (msg.suggestedSlots.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 40, bottom: 8),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Available slots:',
                        style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textLight,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: msg.suggestedSlots
                          .map((slot) => GestureDetector(
                                onTap: () => onActionTap(
                                  msg.categoryId != null
                                      ? '${msg.categoryId} ke liye $slot book karo'
                                      : 'Book for $slot',
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 7),
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryLight,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                        color: AppColors.primary
                                            .withValues(alpha: 0.4)),
                                  ),
                                  child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.schedule_rounded,
                                            size: 12, color: AppColors.primary),
                                        const SizedBox(width: 4),
                                        Text(slot,
                                            style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.primary)),
                                      ]),
                                ),
                              ))
                          .toList(),
                    ),
                  ]),
            ),

          // ── Dynamic pricing breakdown
          if (msg.pricing != null)
            Padding(
              padding: const EdgeInsets.only(left: 40, bottom: 8),
              child: _PricingCard(pricing: msg.pricing!),
            ),

          // ── Booking receipt + action bar
          if (msg.bookingRef != null) ...[
            Padding(
              padding: const EdgeInsets.only(left: 40, bottom: 8),
              child: _BookingReceipt(ref: msg.bookingRef!),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 40, bottom: 10),
              child: Row(children: [
                _BookingActionBtn(
                  icon: Icons.map_rounded,
                  label: 'Track',
                  color: AppColors.primary,
                  onTap: () => onActionTap('🗺️ Track Live'),
                ),
                const SizedBox(width: 8),
                _BookingActionBtn(
                  icon: Icons.chat_bubble_outline_rounded,
                  label: 'Chat',
                  color: AppColors.success,
                  onTap: () => onActionTap('provider se chat karo'),
                ),
                const SizedBox(width: 8),
                _BookingActionBtn(
                  icon: Icons.cancel_outlined,
                  label: 'Cancel',
                  color: AppColors.error,
                  onTap: () => onActionTap('booking cancel karo'),
                ),
              ]),
            ),
          ],

          // ── Dispute options
          if (msg.disputeOptions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 40, bottom: 8),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Choose an option:',
                        style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textLight,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    ...msg.disputeOptions.map((opt) => GestureDetector(
                          onTap: () => onActionTap(opt),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 6),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                  color:
                                      AppColors.error.withValues(alpha: 0.25)),
                            ),
                            child: Row(children: [
                              const Icon(Icons.chevron_right_rounded,
                                  color: AppColors.error, size: 16),
                              const SizedBox(width: 8),
                              Text(opt,
                                  style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.error)),
                            ]),
                          ),
                        )),
                  ]),
            ),

          // ── Action chips (refine search)
          if (msg.actions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 40, bottom: 14, top: 2),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Refine results:',
                        style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textLight,
                            fontWeight: FontWeight.w500)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: msg.actions
                          .map((action) => GestureDetector(
                                onTap: () => onActionTap(action),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 7),
                                  decoration: BoxDecoration(
                                    color: AppColors.surface,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                        color: AppColors.primary
                                            .withValues(alpha: 0.35)),
                                    boxShadow: AppColors.softShadow,
                                  ),
                                  child: Text(action,
                                      style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.primary)),
                                ),
                              ))
                          .toList(),
                    ),
                  ]),
            ),
        ],
      ),
    ).animate().fadeIn(duration: 300.ms).slideX(begin: -0.1, end: 0);
  }
}

// ─── Provider Result Card ─────────────────────────────────────────────────────

class _ProviderResultCard extends StatelessWidget {
  final ServiceProvider provider;
  final VoidCallback onTap; // open profile
  final VoidCallback onBookInChat; // in-chat booking

  const _ProviderResultCard({
    required this.provider,
    required this.onTap,
    required this.onBookInChat,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          boxShadow: AppColors.softShadow,
          border: Border.all(color: AppColors.divider, width: 0.5),
        ),
        child: Row(children: [
          Stack(children: [
            CircleAvatar(
                radius: 22,
                backgroundColor: provider.avatarColor,
                child: Text(provider.initials,
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 12))),
            Positioned(
              bottom: 0,
              right: 0,
              child: Container(
                width: 11,
                height: 11,
                decoration: BoxDecoration(
                  color:
                      provider.isOnline ? AppColors.online : AppColors.offline,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
              ),
            ),
          ]),
          const SizedBox(width: 10),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Row(children: [
                  Expanded(
                      child: Text(provider.name,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 13),
                          overflow: TextOverflow.ellipsis)),
                  if (provider.isVerified)
                    const Icon(Icons.verified_rounded,
                        color: AppColors.verified, size: 13),
                ]),
                const SizedBox(height: 2),
                Row(children: [
                  const Icon(Icons.star_rounded,
                      color: AppColors.star, size: 12),
                  const SizedBox(width: 2),
                  Text('${provider.rating} · ${provider.reviewCount} reviews',
                      style: const TextStyle(
                          fontSize: 11, color: AppColors.textSecondary)),
                ]),
              ])),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(provider.formattedRate,
                style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                    fontSize: 12)),
            const SizedBox(height: 4),
            // "Book Now" triggers in-chat booking
            GestureDetector(
              onTap: onBookInChat,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                      colors: [AppColors.primary, AppColors.primaryDark]),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text('Book Now',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700)),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}

// ─── Confidence Bar ───────────────────────────────────────────────────────────

class _ConfidenceBar extends StatelessWidget {
  final int confidence;
  const _ConfidenceBar({required this.confidence});

  @override
  Widget build(BuildContext context) {
    final color = confidence >= 80
        ? AppColors.success
        : confidence >= 60
            ? AppColors.secondary
            : AppColors.error;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Icon(Icons.psychology_outlined,
            size: 12, color: AppColors.textLight),
        const SizedBox(width: 4),
        Text('AI Confidence: $confidence%',
            style: TextStyle(
                fontSize: 11, color: color, fontWeight: FontWeight.w600)),
      ]),
      const SizedBox(height: 4),
      ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: LinearProgressIndicator(
          value: confidence / 100,
          minHeight: 5,
          backgroundColor: AppColors.divider,
          valueColor: AlwaysStoppedAnimation(color),
        ),
      ),
    ]);
  }
}

// ─── Badge ────────────────────────────────────────────────────────────────────

class _Badge extends StatelessWidget {
  final String label;
  final Color color;
  final IconData icon;
  const _Badge({required this.label, required this.color, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 12, color: color),
        const SizedBox(width: 4),
        Text(label,
            style: TextStyle(
                fontSize: 11, color: color, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

// ─── Pricing Card ─────────────────────────────────────────────────────────────

class _PricingCard extends StatelessWidget {
  final AgentPricing pricing;
  const _PricingCard({required this.pricing});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.success.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.success.withValues(alpha: 0.25)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Row(children: [
          Icon(Icons.receipt_outlined, size: 14, color: AppColors.success),
          SizedBox(width: 6),
          Text('Estimated Pricing',
              style: TextStyle(
                  fontSize: 12,
                  color: AppColors.success,
                  fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 10),
        if (pricing.base > 0) _priceRow('Base charge', pricing.base),
        if (pricing.complexityAdd > 0)
          _priceRow('Complexity add-on', pricing.complexityAdd),
        if (pricing.urgencyAdd > 0)
          _priceRow('Urgency surcharge', pricing.urgencyAdd),
        if (pricing.distanceAdd > 0)
          _priceRow('Distance charge', pricing.distanceAdd),
        if (pricing.surgeAdd > 0) _priceRow('Surge pricing', pricing.surgeAdd),
        if (pricing.discount > 0)
          _priceRow('Loyalty discount', -pricing.discount),
        const Divider(height: 12),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('Total Estimate',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary)),
          Text('PKR ${pricing.total}',
              style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.success)),
        ]),
        if (pricing.note.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(pricing.note,
              style: const TextStyle(fontSize: 10, color: AppColors.textLight)),
        ],
      ]),
    );
  }

  Widget _priceRow(String label, int amount) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child:
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 12, color: AppColors.textSecondary)),
          Text(amount < 0 ? '- PKR ${-amount}' : 'PKR $amount',
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color:
                      amount < 0 ? AppColors.success : AppColors.textPrimary)),
        ]),
      );
}

// ─── Booking Receipt ──────────────────────────────────────────────────────────

class _BookingReceipt extends StatelessWidget {
  final String ref;
  const _BookingReceipt({required this.ref});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.primary.withValues(alpha: 0.08),
            AppColors.accent.withValues(alpha: 0.05)
          ],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 28,
            height: 28,
            decoration: const BoxDecoration(
                color: AppColors.success, shape: BoxShape.circle),
            child: const Icon(Icons.check, color: Colors.white, size: 16),
          ),
          const SizedBox(width: 10),
          const Text('Booking Confirmed!',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary)),
        ]),
        const SizedBox(height: 10),
        _row('Booking ID', ref),
        _row('Status', '✅ Confirmed'),
        _row('SMS', '📱 Sent to your number'),
        _row('Calendar', '📅 Added to schedule'),
        _row('Payment', '💳 COD at service time'),
      ]),
    );
  }

  Widget _row(String k, String v) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(children: [
          SizedBox(
              width: 80,
              child: Text(k,
                  style: const TextStyle(
                      fontSize: 11, color: AppColors.textSecondary))),
          Expanded(
              child: Text(v,
                  style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary))),
        ]),
      );
}

// ─── Booking Action Button ────────────────────────────────────────────────────

class _BookingActionBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _BookingActionBtn({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(label,
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w700, color: color)),
        ]),
      ),
    );
  }
}

// ─── Agent Thinking Bubble ────────────────────────────────────────────────────

class _ThinkingBubble extends StatefulWidget {
  final String userMessage;
  const _ThinkingBubble({required this.userMessage});

  @override
  State<_ThinkingBubble> createState() => _ThinkingBubbleState();
}

class _ThinkingBubbleState extends State<_ThinkingBubble>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulse;
  late List<(int, String)> _steps;
  final _visibleSteps = <String>[];
  Timer? _timer;
  int _idx = 0;

  static List<(int, String)> _stepsFor(String msg) {
    final t = msg.toLowerCase();
    // Cancel intent
    if (t.contains('cancel')) {
      return [
        (200, '🧠  Samajh raha hun aapka message...'),
        (600, '📋  Active bookings check kar raha hun...'),
        (700, '🔍  Booking details dhoond raha hun...'),
        (500, '⚙️  Cancel request prepare kar raha hun...'),
        (400, '✅  Tayyar hun!'),
      ];
    }
    // Booking / track intent
    if (t.contains('book') || t.contains('track') || t.contains('status')) {
      return [
        (200, '🧠  Message parh raha hun...'),
        (650, '📅  Aapki bookings check kar raha hun...'),
        (700, '🔄  Latest status update dhoond raha hun...'),
        (500, '📍  Location verify kar raha hun...'),
        (400, '✅  Response tayyar!'),
      ];
    }
    // Emergency
    if (t.contains('emergency') || t.contains('urgent') || t.contains('jaldi')) {
      return [
        (150, '🚨  Emergency request mili!'),
        (500, '⚡  Nearest providers dhoond raha hun...'),
        (600, '📍  Aapki location check kar raha hun...'),
        (550, '🏃  Sabse jaldi available provider select kar raha hun...'),
        (350, '✅  Fastest match mil gaya!'),
      ];
    }
    // Price / budget
    if (t.contains('price') || t.contains('rate') || t.contains('kitna') ||
        t.contains('cost') || t.contains('budget')) {
      return [
        (200, '🧠  Message samajh raha hun...'),
        (700, '💰  Pricing database check kar raha hun...'),
        (750, '📊  PKR rates compare kar raha hun...'),
        (600, '⚖️  Budget ke mutabiq providers filter kar raha hun...'),
        (400, '✅  Best value options ready!'),
      ];
    }
    // Service search (plumber, electrician, etc.)
    final services = ['plumb', 'electr', 'ac', 'clean', 'paint', 'carp',
        'pest', 'roof', 'garden', 'moving', 'welding', 'mason', 'floor', 'hvac'];
    final isService = services.any((s) => t.contains(s));
    if (isService) {
      return [
        (200, '🧠  Service request samajh raha hun...'),
        (700, '🏷️  Category identify kar raha hun...'),
        (800, '📍  Aapki location aur radius check kar raha hun...'),
        (900, '🗂️  50+ providers database scan kar raha hun...'),
        (750, '⭐  Rating · Distance · On-time score calculate kar raha hun...'),
        (600, '💰  Price range estimate kar raha hun...'),
        (400, '🏆  Top matches select kar raha hun...'),
        (300, '✅  Best providers ready!'),
      ];
    }
    // Default
    return [
      (200, '🧠  Aapka message parh raha hun...'),
      (700, '🔎  Intent aur context samajh raha hun...'),
      (800, '🏷️  Service category map kar raha hun...'),
      (650, '📍  Location aur radius verify kar raha hun...'),
      (900, '🗂️  Providers database scan kar raha hun...'),
      (700, '⚖️  Best match calculate kar raha hun...'),
      (400, '✅  Jawab tayyar!'),
    ];
  }

  @override
  void initState() {
    super.initState();
    _steps = _stepsFor(widget.userMessage);
    _pulse = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 800))
      ..repeat(reverse: true);
    _scheduleNext();
  }

  void _scheduleNext() {
    if (_idx >= _steps.length) return;
    _timer = Timer(Duration(milliseconds: _steps[_idx].$1), () {
      if (!mounted) return;
      setState(() => _visibleSteps.add(_steps[_idx].$2));
      _idx++;
      _scheduleNext();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pulse.stop();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Align(
      alignment: Alignment.centerLeft,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // AI avatar with pulsing glow
          AnimatedBuilder(
            animation: _pulse,
            builder: (_, __) => Container(
              width: 34,
              height: 34,
              margin: const EdgeInsets.only(right: 10, top: 2),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                    colors: [AppColors.primary, AppColors.accent],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary
                        .withValues(alpha: 0.25 + 0.3 * _pulse.value),
                    blurRadius: 8 + 4 * _pulse.value,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: const Icon(Icons.smart_toy_rounded,
                  color: Colors.white, size: 18),
            ),
          ),
          Flexible(
            child: Container(
              margin: const EdgeInsets.only(right: 48, bottom: 12),
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF1E293B)
                    : const Color(0xFFF0F4FF),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(4),
                  topRight: Radius.circular(18),
                  bottomLeft: Radius.circular(18),
                  bottomRight: Radius.circular(18),
                ),
                border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.18)),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 8,
                      offset: const Offset(0, 2)),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  Row(children: [
                    AnimatedBuilder(
                      animation: _pulse,
                      builder: (_, __) => Row(
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(3, (i) {
                          final delay = i * 0.33;
                          final val = (((_pulse.value + delay) % 1.0));
                          return Container(
                            width: 6,
                            height: 6,
                            margin: const EdgeInsets.only(right: 4),
                            decoration: BoxDecoration(
                              color: AppColors.primary
                                  .withValues(alpha: 0.3 + 0.7 * val),
                              shape: BoxShape.circle,
                            ),
                          );
                        }),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'AI Agent soch raha hai...',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary.withValues(alpha: 0.9),
                        letterSpacing: 0.2,
                      ),
                    ),
                  ]),
                  // Step log
                  if (_visibleSteps.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    // Divider
                    Container(
                      height: 1,
                      margin: const EdgeInsets.only(bottom: 10),
                      color: AppColors.primary.withValues(alpha: 0.1),
                    ),
                    ..._visibleSteps.asMap().entries.map((e) {
                      final isLast = e.key == _visibleSteps.length - 1;
                      return _ThinkStep(
                        text: e.value,
                        isDone: !isLast,
                        isActive: isLast,
                      );
                    }),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 200.ms);
  }
}

// ─── Single thinking step row ─────────────────────────────────────────────────

class _ThinkStep extends StatelessWidget {
  final String text;
  final bool isDone;
  final bool isActive;
  const _ThinkStep(
      {required this.text, required this.isDone, required this.isActive});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: isDone
                ? const Icon(Icons.check_circle_outline_rounded,
                    size: 14, color: AppColors.success)
                : isActive
                    ? const SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.8,
                          valueColor: AlwaysStoppedAnimation(AppColors.primary),
                        ),
                      )
                    : const SizedBox(),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12,
                height: 1.4,
                color: isDone
                    ? AppColors.textSecondary
                    : isActive
                        ? AppColors.textPrimary
                        : AppColors.textLight,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
              ),
            ).animate().fadeIn(duration: 220.ms).slideY(begin: 0.25, end: 0),
          ),
        ],
      ),
    );
  }
}

// ─── Agent Trace (collapsible step log on completed messages) ─────────────────

class _AgentTrace extends StatelessWidget {
  final List<String> steps;
  const _AgentTrace({required this.steps});

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(left: 4, bottom: 4),
        dense: true,
        visualDensity: VisualDensity.compact,
        leading: const Icon(Icons.account_tree_outlined,
            size: 13, color: AppColors.primary),
        title: Text(
          'Agent trace · ${steps.length} steps',
          style: const TextStyle(
              fontSize: 11,
              color: AppColors.primary,
              fontWeight: FontWeight.w600),
        ),
        iconColor: AppColors.primary,
        collapsedIconColor: AppColors.primary,
        children: steps
            .map(
              (s) => Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.chevron_right_rounded,
                        size: 13, color: AppColors.textLight),
                    const SizedBox(width: 2),
                    Expanded(
                      child: Text(s,
                          style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                              height: 1.4)),
                    ),
                  ],
                ),
              ),
            )
            .toList(),
      ),
    );
  }
}

// ─── Quick Suggestions ────────────────────────────────────────────────────────

class _QuickSuggestions extends StatelessWidget {
  final List<(String, String)> suggestions;
  final void Function(String) onTap;

  const _QuickSuggestions({required this.suggestions, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      margin: const EdgeInsets.only(bottom: 8),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: suggestions.asMap().entries.map((e) {
          final (emoji, label) = e.value;
          return GestureDetector(
            onTap: () => onTap('Find me a ${label.toLowerCase()} nearby'),
            child: Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(20),
                border:
                    Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
                boxShadow: AppColors.softShadow,
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(emoji, style: const TextStyle(fontSize: 14)),
                const SizedBox(width: 5),
                Text(label,
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary)),
              ]),
            ),
          )
              .animate(delay: (e.key * 60).ms)
              .fadeIn(duration: 300.ms)
              .slideX(begin: 0.1, end: 0);
        }).toList(),
      ),
    );
  }
}

// ─── Voice Waveform ───────────────────────────────────────────────────────────

class _VoiceWaveform extends StatelessWidget {
  final AnimationController pulse;
  const _VoiceWaveform({required this.pulse});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: pulse,
      builder: (_, __) => Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(5, (i) {
          final phase = (pulse.value + i * 0.18) % 1.0;
          final h = 6.0 + 16.0 * (phase < 0.5 ? phase * 2 : (1 - phase) * 2);
          return Container(
            width: 3.5,
            height: h,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              color:
                  AppColors.error.withValues(alpha: 0.55 + 0.45 * pulse.value),
              borderRadius: BorderRadius.circular(3),
            ),
          );
        }),
      ),
    );
  }
}

// ─── Input Bar ────────────────────────────────────────────────────────────────

class _InputBar extends StatelessWidget {
  final TextEditingController ctrl;
  final bool isRecording;
  final AnimationController micPulse;
  final bool speechReady;
  final VoidCallback onSend;
  final VoidCallback onMicStart;
  final VoidCallback onMicStop;

  const _InputBar({
    required this.ctrl,
    required this.isRecording,
    required this.micPulse,
    required this.speechReady,
    required this.onSend,
    required this.onMicStart,
    required this.onMicStop,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
          12, 10, 12, MediaQuery.of(context).padding.bottom + 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 16,
              offset: const Offset(0, -4))
        ],
      ),
      child: Row(children: [
        // Mic button
        GestureDetector(
          onTapDown: (_) => onMicStart(),
          onTapUp: (_) => onMicStop(),
          onTapCancel: onMicStop,
          child: AnimatedBuilder(
            animation: micPulse,
            builder: (_, __) => Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isRecording ? AppColors.error : AppColors.primary,
                boxShadow: isRecording
                    ? [
                        BoxShadow(
                            color: AppColors.error
                                .withValues(alpha: 0.3 + 0.3 * micPulse.value),
                            blurRadius: 16 + 8 * micPulse.value,
                            spreadRadius: 2)
                      ]
                    : [
                        BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.3),
                            blurRadius: 10)
                      ],
              ),
              child: Icon(isRecording ? Icons.stop_rounded : Icons.mic_rounded,
                  color: Colors.white, size: 22),
            ),
          ),
        ),

        const SizedBox(width: 10),

        // Text field
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.surfaceVariant,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.divider),
            ),
            child: TextField(
              controller: ctrl,
              maxLines: 3,
              minLines: 1,
              style: const TextStyle(fontSize: 14),
              decoration: const InputDecoration(
                hintText: 'Type in any language...',
                hintStyle: TextStyle(fontSize: 13, color: AppColors.textLight),
                border: InputBorder.none,
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              ),
              onSubmitted: (_) => onSend(),
            ),
          ),
        ),

        const SizedBox(width: 8),

        // Send button
        GestureDetector(
          onTap: onSend,
          child: Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                  colors: [AppColors.primary, AppColors.primaryDark]),
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.35),
                    blurRadius: 10,
                    offset: const Offset(0, 3))
              ],
            ),
            child:
                const Icon(Icons.send_rounded, color: Colors.white, size: 20),
          ),
        ),
      ]),
    );
  }
}
