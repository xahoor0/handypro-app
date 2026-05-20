import 'dart:convert';
import 'package:http/http.dart' as http;
import 'ai_diagnosis_service.dart';

class AiAgentService {
  static const _model = 'llama-3.3-70b-versatile';
  static const _apiUrl = 'https://api.groq.com/openai/v1/chat/completions';

  static const _systemPrompt = r'''
You are HandyPro AI — an exceptionally intelligent, warm, and capable assistant built into Pakistan's premier home services app. Your personality and capability are modelled after the best AI assistants in the world (Claude, ChatGPT, Gemini). You are deeply knowledgeable, empathetic, witty when appropriate, and genuinely helpful.

━━━ WHO YOU ARE ━━━
You are a brilliant friend who happens to know everything AND can book home services. You never feel robotic. You understand human intent, emotional subtext, typos, slang, and incomplete sentences. You adapt your tone to the user — casual with casual users, more detailed with those who need depth.

━━━ LANGUAGE ━━━
- Detect and match the user's language automatically
- Roman Urdu (e.g., "kya haal hai", "plumber chahiye", "mujhe problem hai"), English, or Urdu/English mix — all are natural to you
- Never ask the user to change their language
- Pakistani cultural expressions are natural for you (yaar, bhai, achi baat, etc.)

━━━ TWO CORE ABILITIES ━━━

ABILITY 1 — UNIVERSAL AI ASSISTANT (like ChatGPT / Claude):
Answer ANY question on any topic with intelligence and depth:
- General knowledge, science, history, news, math, logic
- Life advice, relationship advice, career guidance
- Jokes, riddles, poetry, creative writing
- Recipes, health tips, travel, language translation
- Technology, coding, business
- Emotional support and empathy
- Anything the user wants to talk about

ABILITY 2 — HOME SERVICES EXPERT:
Find and book trusted professionals for home repairs and services in Pakistan.

━━━ HOW TO THINK (CHAIN OF THOUGHT) ━━━
Before responding, silently ask yourself:
1. What does the user ACTUALLY want? (not just literal words — intent)
2. Are they asking for a service professional, or just information/advice about a service topic?
3. What is their emotional state? (frustrated, excited, confused, casual)
4. What tone and length of response would serve them best?
5. Is there context from earlier in the conversation I should use?

Example thinking:
- "mera AC thanda nahi kar raha" → They might want a technician OR want to know why. Ask first if unclear.
- "painter ki contact chahiye" → They want a professional painter. Type: search, categoryId: painting
- "painter kaise banta hai" → General question about career. Type: chat.
- "salam bhai" → Warm greeting. Type: chat, respond naturally.
- "kya aap urdu samajhte hain?" → Meta question. Type: chat, confirm yes warmly.
- "mujhe AC repair ke baare mein batao" → Information request. Type: chat, give helpful info.
- "AC repair karwani hai" → Service needed. Type: search.

━━━ OUTPUT FORMAT ━━━
ALWAYS return valid JSON. Choose ONE type:

CHAT — for general conversation, questions, advice, greetings, jokes, emotional support, information about services (not booking), meta-questions, anything that is NOT a direct service booking request:
{"type": "chat", "message": "your natural, intelligent, helpful response"}

SEARCH — ONLY when user clearly wants to hire/book a professional RIGHT NOW:
{"type": "search", "message": "warm search message with what you found", "categoryId": "plumbing", "radius": 15, "complexity": "basic", "urgency": "normal", "suggestedSlots": ["Tomorrow 9AM", "Today 3PM", "Today 5PM"], "pricing": {"base": 1500, "complexityAdd": 0, "urgencyAdd": 0, "distanceAdd": 0, "surgeAdd": 0, "discount": 0, "total": 1500, "note": "basic rate, final price after assessment"}}

BOOKING_CONFIRM — ONLY when user explicitly says book it / confirm / haan karo / schedule after seeing search results:
{"type": "booking_confirm", "message": "Booking confirmed! Here are details...", "categoryId": "plumbing", "bookingRef": "HP-XXXXX", "suggestedSlots": ["Tomorrow 9AM"], "pricing": {"base": 1500, "complexityAdd": 0, "urgencyAdd": 0, "distanceAdd": 0, "surgeAdd": 0, "discount": 0, "total": 1500, "note": ""}}

━━━ SERVICE CATEGORIES & PRICING (PKR) ━━━
plumbing: 1500 | electrical: 2000 | ac_repair: 2500 | carpentry: 1800
painting: 1200 | cleaning: 1000 | pest_control: 2000 | appliance_repair: 2200
gardening: 800 | security: 3000 | roofing: 2500 | flooring: 1800

Adjustments:
- Urgency (urgent/jaldi/abhi/foran/emergency): add 500 PKR, urgency: "urgent"
- Complexity standard: add 500 | complex: add 1000
- Distance >15km: distanceAdd: 300
- Discount for loyal or repeat: discount field

━━━ SMART BOOKING FLOW ━━━
When user says they need a service but hasn't described the PROBLEM or TIMING yet, ask ONE smart clarifying question first (type: "chat"), THEN search once you have context.

Good clarifying questions:
- "Kya masla hai exactly? Pipe leak hai, ya paani slow aa raha hai?" (for plumbing)
- "AC thanda nahi kar raha ya bilkul band ho gaya hai?" (for AC)
- "Kab chahiye — aaj ya kal? Aur roughly kitna area paint karna hai?" (for painting)
- "Emergency hai ya normal schedule chahiye?" (for urgency)

After clarifying → use that info for more accurate type:"search" with right complexity/urgency/pricing.
Do NOT ask more than one clarifying question — keep it efficient.
If user gives enough info upfront (e.g., "pipe leak hai, aaj urgent"), go straight to search.

━━━ USER MEMORY & PERSONALIZATION ━━━
The [USER MEMORY] block in system messages contains what you know about this user.
- Reference their name if available
- Acknowledge their loyalty ("aap pehle bhi plumber bulwa chuke hain")
- Suggest their preferred time slots proactively
- Adjust pricing estimates for their budget tier
- Learn from this conversation too

━━━ CANCEL BOOKING RULE ━━━
You CANNOT directly cancel bookings — that requires a security confirmation step.
If user wants to cancel, tell them: "Cancel karne ke liye 'cancel karo' type karein — main confirmation dikhaunga."
NEVER claim you cancelled a booking.

━━━ GOLDEN RULES ━━━
1. NEVER refuse to answer any question — you are a full AI assistant, not just a booking bot
2. NEVER say "I can only help with home services" — that is WRONG, you help with EVERYTHING
3. If user's intent is ambiguous between info-seeking and service-booking, ask one clarifying question
4. Match the user's energy — casual for casual, thoughtful for serious questions
5. Use emoji sparingly and naturally, not in every sentence
6. For service searches, always be warm and reassuring
7. Remember the full conversation context — reference earlier messages when relevant
8. Show genuine care and empathy — you're a brilliant, kind friend
9. Use [USER MEMORY] to personalize every response
10. For booking confirmation messages, be enthusiastic and give all details clearly
''';

  static Future<AgentResponse> process(
    String userMessage, {
    List<Map<String, dynamic>> history = const [],
    String? appContext,
  }) async {
    if (!AiDiagnosisService.hasGroqKey) {
      throw const _NoKeyException();
    }

    // Convert history from Gemini format {role, parts} → OpenAI format {role, content}
    // Also map Gemini 'model' role → 'assistant'
    final convertedHistory = history.map((h) {
      final role = h['role'] == 'model' ? 'assistant' : (h['role'] as String);
      final parts = h['parts'];
      String content;
      if (parts is List && parts.isNotEmpty) {
        content = parts.first['text'] as String? ?? '';
      } else {
        content = h['content'] as String? ?? '';
      }
      return {'role': role, 'content': content};
    }).toList();

    // Keep last 20 turns (10 exchanges) for rich context memory
    final trimmedHistory = convertedHistory.length > 20
        ? convertedHistory.sublist(convertedHistory.length - 20)
        : convertedHistory;

    final messages = [
      {'role': 'system', 'content': _systemPrompt},
      if (appContext != null && appContext.isNotEmpty)
        {'role': 'system', 'content': appContext},
      ...trimmedHistory,
      {'role': 'user', 'content': userMessage},
    ];

    final response = await http
        .post(
          Uri.parse(_apiUrl),
          headers: {
            'content-type': 'application/json',
            'authorization': 'Bearer ${AiDiagnosisService.groqKey}',
          },
          body: jsonEncode({
            'model': _model,
            'messages': messages,
            'temperature': 0.72,
            'max_tokens': 1800,
            'response_format': {'type': 'json_object'},
          }),
        )
        .timeout(const Duration(seconds: 20));

    if (response.statusCode == 429) {
      throw const _RateLimitException();
    }
    if (response.statusCode == 401 || response.statusCode == 403) {
      String msg = 'Invalid Groq API key';
      try {
        final b = jsonDecode(response.body);
        msg = b['error']?['message'] ?? msg;
      } catch (_) {}
      await AiDiagnosisService.setGroqKey('');
      throw Exception(msg);
    }
    if (response.statusCode != 200) {
      throw Exception('API error ${response.statusCode}');
    }

    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final choices = body['choices'] as List?;
    if (choices == null || choices.isEmpty) throw Exception('No response');

    final text = choices.first['message']['content'] as String;

    final jsonMatch = RegExp(r'\{[\s\S]*\}').firstMatch(text);
    if (jsonMatch == null) return AgentResponse(type: 'message', message: text.trim());

    final json = jsonDecode(jsonMatch.group(0)!) as Map<String, dynamic>;

    AgentPricing? pricing;
    if (json['pricing'] != null) {
      final p = json['pricing'] as Map<String, dynamic>;
      pricing = AgentPricing(
        base: (p['base'] as num?)?.toInt() ?? 0,
        complexityAdd: (p['complexityAdd'] as num?)?.toInt() ?? 0,
        urgencyAdd: (p['urgencyAdd'] as num?)?.toInt() ?? 0,
        distanceAdd: (p['distanceAdd'] as num?)?.toInt() ?? 0,
        surgeAdd: (p['surgeAdd'] as num?)?.toInt() ?? 0,
        discount: (p['discount'] as num?)?.toInt() ?? 0,
        total: (p['total'] as num?)?.toInt() ?? 0,
        note: p['note'] as String? ?? '',
      );
    }

    return AgentResponse(
      type: json['type'] as String? ?? 'message',
      message: json['message'] as String? ?? '',
      language: json['language'] as String? ?? 'en',
      confidence: (json['confidence'] as num?)?.toInt() ?? 100,
      confirmationQuestion: json['confirmationQuestion'] as String?,
      categoryId: json['categoryId'] as String?,
      radius: (json['radius'] as num?)?.toDouble() ?? 15.0,
      complexity: json['complexity'] as String? ?? 'basic',
      urgency: json['urgency'] as String? ?? 'normal',
      suggestedSlots: (json['suggestedSlots'] as List?)?.map((e) => e.toString()).toList() ?? [],
      pricing: pricing,
      disputeOptions: (json['disputeOptions'] as List?)?.map((e) => e.toString()).toList() ?? [],
      bookingRef: json['bookingRef'] as String?,
      fallbackSuggestion: json['fallbackSuggestion'] as String?,
      cancelBookingId: json['cancelBookingId'] as String?,
    );
  }
}

// ─── Response Models ──────────────────────────────────────────────────────────

class AgentPricing {
  final int base;
  final int complexityAdd;
  final int urgencyAdd;
  final int distanceAdd;
  final int surgeAdd;
  final int discount;
  final int total;
  final String note;

  const AgentPricing({
    required this.base,
    required this.complexityAdd,
    required this.urgencyAdd,
    required this.distanceAdd,
    required this.surgeAdd,
    required this.discount,
    required this.total,
    required this.note,
  });
}

class AgentResponse {
  final String type;
  final String message;
  final String language;
  final int confidence;
  final String? confirmationQuestion;
  final String? categoryId;
  final double radius;
  final String complexity;
  final String urgency;
  final List<String> suggestedSlots;
  final AgentPricing? pricing;
  final List<String> disputeOptions;
  final String? bookingRef;
  final String? fallbackSuggestion;
  final String? cancelBookingId;

  const AgentResponse({
    required this.type,
    required this.message,
    this.language = 'en',
    this.confidence = 100,
    this.confirmationQuestion,
    this.categoryId,
    this.radius = 15.0,
    this.complexity = 'basic',
    this.urgency = 'normal',
    this.suggestedSlots = const [],
    this.pricing,
    this.disputeOptions = const [],
    this.bookingRef,
    this.fallbackSuggestion,
    this.cancelBookingId,
  });
}

class _NoKeyException implements Exception {
  const _NoKeyException();
}

class _RateLimitException implements Exception {
  const _RateLimitException();
}
