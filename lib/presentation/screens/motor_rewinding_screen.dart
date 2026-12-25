import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dr_fix/core/localization/app_translations.dart';
import 'package:dr_fix/data/models/diagnostic_report_model.dart';
import 'package:dr_fix/data/models/motor_rewinding_card_model.dart';
import 'package:dr_fix/data/services/motor_rewinding_storage_service.dart';
import 'package:dr_fix/data/services/pdf_export_service.dart';
import 'package:dr_fix/main.dart';
import 'package:dr_fix/presentation/providers/auth_provider.dart';
import 'package:dr_fix/presentation/screens/login_screen.dart';
import 'package:dr_fix/presentation/screens/procurement_and_companies_screen.dart';
import 'package:dr_fix/presentation/widgets/contextual_diagnostic_chat_sheet.dart';
import 'package:dr_fix/presentation/widgets/custom_drawer.dart';

class MotorRewindingScreen extends ConsumerStatefulWidget {
  final String? initialCardId;
  const MotorRewindingScreen({Key? key, this.initialCardId}) : super(key: key);

  @override
  ConsumerState<MotorRewindingScreen> createState() =>
      _MotorRewindingScreenState();
}

class _MotorRewindingScreenState extends ConsumerState<MotorRewindingScreen>
    with SingleTickerProviderStateMixin {
  static const Color _brandBlue = Color(0xFF0F75BC);
  static const Color _brandBlueLight = Color(0xFF1988D8);

  late final TabController _tabController;

  // ── 1. حاسبة خطوة اللف والمجاري ──────────────────────────────────
  final _slotsCtrl = TextEditingController(text: '36');
  int _poles = 4;
  int _phases = 3;

  // ── 2. حاسبة قطر ومساحة السلك والتوازي ──────────────────────────
  final _wireDiameterCtrl = TextEditingController(text: '1.00');

  // ── 3. حاسبة التيار الاسمي للمحرك ────────────────────────────────
  final _powerCtrl = TextEditingController(text: '7.5');
  bool _isHpUnit = false; // false = kW, true = HP
  final _voltageCtrl = TextEditingController(text: '380');
  bool _isThreePhase = true;
  final _pfCtrl = TextEditingController(text: '0.85');

  // ── نموذج بطاقة بيانات اللف (Tab 2) ─────────────────────────────
  List<MotorRewindingCardModel> _savedCards = [];
  String? _activeCardId;
  final _cardTitleCtrl = TextEditingController();
  final _cardPowerCtrl = TextEditingController();
  final _cardVoltageCtrl = TextEditingController(text: '380V');
  final _cardFreqCtrl = TextEditingController(text: '50Hz');
  final _cardRpmCtrl = TextEditingController(text: '1450');
  String _connectionType = 'Delta (Δ)';
  String _groupConnectionType = 'Series';
  final _cardSlotsCtrl = TextEditingController(text: '24');
  final _cardPitchCtrl = TextEditingController(text: '1-7');
  final _cardTurnsCtrl = TextEditingController();
  final _cardWireCtrl = TextEditingController();
  final _cardCopperCtrl = TextEditingController();
  final _cardNotesCtrl = TextEditingController();
  bool _isExportingPdf = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadSavedCards();
  }

  Future<void> _loadSavedCards() async {
    final cards = await MotorRewindingStorageService.loadCards();
    if (!mounted) return;
    MotorRewindingCardModel? target;
    if (widget.initialCardId != null && cards.isNotEmpty) {
      target = cards.firstWhere(
        (c) => c.id == widget.initialCardId,
        orElse: () => cards.first,
      );
    }
    setState(() {
      _savedCards = cards;
      if (target != null) {
        _applyCardToControllers(target);
      }
    });
    if (widget.initialCardId != null) {
      _tabController.animateTo(1);
    }
  }

  void _applyCardToControllers(MotorRewindingCardModel card) {
    _activeCardId = card.id;
    _cardTitleCtrl.text = card.title;
    _cardPowerCtrl.text = card.power;
    _cardVoltageCtrl.text = card.voltage;
    _cardFreqCtrl.text = card.frequency;
    _cardRpmCtrl.text = card.rpm;
    _connectionType = card.connectionType;
    _groupConnectionType = card.groupConnection;
    _cardSlotsCtrl.text = card.slotsCount;
    _cardPitchCtrl.text = card.coilPitch;
    _cardTurnsCtrl.text = card.turnsCount;
    _cardWireCtrl.text = card.wireGauge;
    _cardCopperCtrl.text = card.copperWeight;
    _cardNotesCtrl.text = card.notes;
  }

  MotorRewindingCardModel _buildCurrentCardModel() {
    final existing = _savedCards.where((c) => c.id == _activeCardId).firstOrNull;
    final now = DateTime.now().toIso8601String();
    return MotorRewindingCardModel(
      id: _activeCardId ?? 'REW_${DateTime.now().millisecondsSinceEpoch}',
      title: _cardTitleCtrl.text.trim(),
      power: _cardPowerCtrl.text.trim(),
      voltage: _cardVoltageCtrl.text.trim(),
      frequency: _cardFreqCtrl.text.trim(),
      rpm: _cardRpmCtrl.text.trim(),
      connectionType: _connectionType,
      groupConnection: _groupConnectionType,
      slotsCount: _cardSlotsCtrl.text.trim(),
      coilPitch: _cardPitchCtrl.text.trim(),
      turnsCount: _cardTurnsCtrl.text.trim(),
      wireGauge: _cardWireCtrl.text.trim(),
      copperWeight: _cardCopperCtrl.text.trim(),
      notes: _cardNotesCtrl.text.trim(),
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );
  }

  Future<void> _saveCurrentCard(bool isRtl, {bool showSnack = true}) async {
    final card = _buildCurrentCardModel();
    _activeCardId = card.id;
    final updated = await MotorRewindingStorageService.upsertCard(card);
    if (!mounted) return;
    setState(() => _savedCards = updated);
    if (showSnack) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          backgroundColor: const Color(0xFF059669),
          content: Text(
            _tr(
              'تم حفظ بطاقة لف المحرك في السجل المحلي',
              'Motor rewinding card saved locally',
              'موٹر ریوائنڈنگ کارڈ مقامی طور پر محفوظ ہو گیا',
              'मोटर रिवाइंडिंग कार्ड स्थानीय रूप से सहेजा गया',
            ),
          ),
        ),
      );
    }
  }

  void _startNewCard() {
    setState(() {
      _activeCardId = null;
      _cardTitleCtrl.clear();
      _cardPowerCtrl.clear();
      _cardVoltageCtrl.text = '380V';
      _cardFreqCtrl.text = '50Hz';
      _cardRpmCtrl.text = '1450';
      _connectionType = 'Delta (Δ)';
      _groupConnectionType = 'Series';
      _cardSlotsCtrl.text = '24';
      _cardPitchCtrl.text = '1-7';
      _cardTurnsCtrl.clear();
      _cardWireCtrl.clear();
      _cardCopperCtrl.clear();
      _cardNotesCtrl.clear();
    });
  }

  Future<void> _deleteActiveCard(bool isRtl) async {
    if (_activeCardId == null) return;
    final updated = await MotorRewindingStorageService.deleteCard(_activeCardId!);
    if (!mounted) return;
    setState(() {
      _savedCards = updated;
      _startNewCard();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _tr('تم حذف البطاقة', 'Card deleted', 'کارڈ حذف کر دیا گیا', 'कार्ड हटाया गया'),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    _slotsCtrl.dispose();
    _wireDiameterCtrl.dispose();
    _powerCtrl.dispose();
    _voltageCtrl.dispose();
    _pfCtrl.dispose();
    _cardTitleCtrl.dispose();
    _cardPowerCtrl.dispose();
    _cardVoltageCtrl.dispose();
    _cardFreqCtrl.dispose();
    _cardRpmCtrl.dispose();
    _cardSlotsCtrl.dispose();
    _cardPitchCtrl.dispose();
    _cardTurnsCtrl.dispose();
    _cardWireCtrl.dispose();
    _cardCopperCtrl.dispose();
    _cardNotesCtrl.dispose();
    super.dispose();
  }

  Future<bool> _checkGuestQuotaAndIncrement(bool isRtl) async {
    final user = ref.read(authProvider).user;
    if (user != null && !user.isGuest) return true;

    final prefs = await SharedPreferences.getInstance();
    final todayStr = DateTime.now().toIso8601String().substring(0, 10);
    final quotaKey = 'guest_quota_$todayStr';
    final int currentUsage = prefs.getInt(quotaKey) ?? 0;

    if (currentUsage >= 3) {
      if (mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                const Icon(Icons.lock_clock_rounded, color: Color(0xFFD97706), size: 24),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _tr(
                      'اكتمل الحد اليومي التجريبي (3/3)',
                      'Daily Guest Limit Reached (3/3)',
                      'مہمان کی روزانہ حد مکمل ہو گئی (3/3)',
                      'दैनिक अतिथि सीमा पूरी हो गई (3/3)',
                    ),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Tajawal',
                    ),
                  ),
                ),
              ],
            ),
            content: Text(
              _tr(
                'لقد استنفدت الفحوصات الـ 3 المخصصة للوضع التجريبي لهذا اليوم. للتمتع بفحوصات ومساعد ذكي غير محدود، يرجى إنشاء حساب أو تسجيل الدخول.',
                'You have reached your 3 daily trial attempts for today. To get unlimited AI assistance and diagnostics, please sign in or register.',
                'آپ نے آج کے 3 آزمائشی مواقع استعمال کر لیے ہیں۔ لامحدود AI مدد اور تشخیص کے لیے براہ کرم سائن ان یا رجسٹر کریں۔',
                'आपने आज के लिए अपने 3 दैनिक परीक्षण प्रयास पूरे कर लिए हैं। असीमित AI सहायता और निदान के लिए कृपया साइन इन या रजिस्टर करें।',
              ),
              style: const TextStyle(
                fontSize: 12.5,
                color: Color(0xFF334155),
                height: 1.5,
                fontFamily: 'Tajawal',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(
                  _tr('إغلاق', 'Close', 'بند کریں', 'बंद करें'),
                  style: const TextStyle(color: Colors.grey),
                ),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _brandBlue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                icon: const Icon(Icons.login_rounded, size: 16),
                label: Text(
                  _tr(
                    'تسجيل الدخول الآن',
                    'Sign In Now',
                    'ابھی سائن ان کریں',
                    'अभी साइन इन करें',
                  ),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    fontFamily: 'Tajawal',
                  ),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                  );
                },
              ),
            ],
          ),
        );
      }
      return false;
    }

    await prefs.setInt(quotaKey, currentUsage + 1);
    return true;
  }

  Future<void> _openRewindingAiAssistant(bool isRtl) async {
    final allowed = await _checkGuestQuotaAndIncrement(isRtl);
    if (!allowed || !mounted) return;

    final slots = _slotsCtrl.text.trim();
    final wire = _wireDiameterCtrl.text.trim();
    final power = _powerCtrl.text.trim();
    final unit = _isHpUnit ? 'HP' : 'kW';

    final report = DiagnosticReportModel(
      primaryDiagnosis: PrimaryDiagnosis(
        faultName: isRtl
            ? 'استشارة ورشة لف المحركات الكهربائية'
            : 'Electric Motor Rewinding Consultation',
        confidenceScore: 95,
        mechanicalExplanation: isRtl
            ? 'بيانات الورشة الحالية: المجاري $slots، الأقطاب $_poles، القطر $wire mm، القدرة $power $unit.'
            : 'Active workshop context: $slots slots, $_poles poles, wire $wire mm, power $power $unit.',
      ),
      differentialDiagnoses: const [],
      oshaSafetyAlerts: [
        isRtl
            ? 'افصل مصدر القدرة وتأكد من تفريغ المكثفات وفحص العزل بالميجر (Megger) قبل التشغيل.'
            : 'Disconnect power, discharge capacitors, and test insulation with a Megger before energizing.',
      ],
      dynamicRiskQuestions: const [],
      actionableSteps: const [],
      potentialPartsToInspect: const [],
    );

    final lang = ref.read(localeProvider).languageCode;
    final targetLang = AppTr.t(
      lang,
      ar: 'العربية الهندسية الواضحة',
      en: 'Clear Technical English',
      ur: 'واضح تکنیکی اردو (Urdu)',
      hi: 'स्पष्ट तकनीकी हिंदी (Hindi)',
    );

    final systemPrompt = '''
أنت مهندس خبير في ورشة لف المحركات الكهربائية لدى Dr. Fix.
تساعد الفنيين في:
1. حسابات لف المحركات (المجاري، الأقطاب، خطوة اللف، عدد اللفات، وتوزيع المجموعات).
2. تحويل أقطار الأسلاك النحاسية المعزولة (Single / Parallel Strands) وحساب مساحة المقطع والتيار الاسمي.
3. توصيلات Star (Y) و Delta (Δ) و Dahlander والمحركات أحادية الطور ومكثفات البدء والتشغيل.
4. تشخيص أسباب احتراق الملفات (فقدان فاز، رطوبة، حمل زائد، تآكل البيرنج) واختبارات الميجر.

بيانات الفني الحالية على الشاشة:
- عدد المجاري: $slots | الأقطاب: $_poles | الأوجه: $_phases
- قطر السلك المقاس: $wire mm
- القدرة: $power $unit | الجهد: ${_voltageCtrl.text.trim()}V

أجب بدقة هندسية عملية، وباختصار منظم (Markdown) بدون JSON.
اللغة المطلوبة: $targetLang.
''';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ContextualDiagnosticChatSheet(
        report: report,
        isRtl: isRtl,
        langCode: lang,
        trackSuffix: 'REWINDING',
        customHeaderTitle: AppTr.t(
          lang,
          ar: 'مساعد اللف الذكي (AI)',
          en: 'Smart Rewinding Assistant (AI)',
          ur: 'اسمارٹ ریوائنڈنگ اسسٹنٹ (AI)',
          hi: 'स्मार्ट रिवाइंडिंग सहायक (AI)',
        ),
        customSystemPrompt: systemPrompt,
      ),
    );
  }

  Future<void> _exportMotorCardPdf(BuildContext context, bool isRtl) async {
    if (_isExportingPdf) return;
    setState(() => _isExportingPdf = true);

    try {
      await _saveCurrentCard(isRtl, showSnack: false);
      final box = context.findRenderObject() as RenderBox?;
      final origin = box != null ? box.localToGlobal(Offset.zero) & box.size : null;

      await PdfExportService.exportAndShareMotorRewindingCard(
        isRtl: isRtl,
        langCode: ref.read(localeProvider).languageCode,
        power: _cardPowerCtrl.text,
        voltage: _cardVoltageCtrl.text,
        frequency: _cardFreqCtrl.text,
        rpm: _cardRpmCtrl.text,
        connectionType: _connectionType,
        groupConnection: _groupConnectionType,
        slotsCount: _cardSlotsCtrl.text,
        coilPitch: _cardPitchCtrl.text,
        turnsCount: _cardTurnsCtrl.text,
        wireGauge: _cardWireCtrl.text,
        copperWeight: _cardCopperCtrl.text,
        notes: _cardNotesCtrl.text,
        sharePositionOrigin: origin,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red.shade700,
            content: Text(
              isRtl
                  ? 'تعذر إنشاء ملف PDF حالياً: $e'
                  : 'Failed to generate PDF: $e',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isExportingPdf = false);
      }
    }
  }

  String get _lang => ref.read(localeProvider).languageCode;
  String _tr(String ar, String en, String ur, String hi) =>
      AppTr.t(_lang, ar: ar, en: en, ur: ur, hi: hi);

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final lang = locale.languageCode;
    final bool isRtl = isRtlLocale(locale);

    return Directionality(
      textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0.5,
          centerTitle: true,
          iconTheme: const IconThemeData(color: Color(0xFF1E293B)),
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: _brandBlue.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.settings_suggest_rounded,
                  color: _brandBlue,
                  size: 18,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                AppTr.t(
                  lang,
                  ar: 'ورشة لف المحركات',
                  en: 'Motor Rewinding Workshop',
                  ur: 'موٹر ریوائنڈنگ ورکشاپ',
                  hi: 'मोटर रिवाइंडिंग वर्कशॉप',
                ),
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: _brandBlue,
                ),
              ),
            ],
          ),
          bottom: TabBar(
            controller: _tabController,
            labelColor: _brandBlue,
            unselectedLabelColor: const Color(0xFF64748B),
            indicatorColor: _brandBlue,
            indicatorWeight: 2.5,
            labelStyle: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
              fontFamily: 'Tajawal',
            ),
            tabs: [
              Tab(
                icon: const Icon(Icons.calculate_rounded, size: 18),
                text: _tr('الحاسبات الهندسية', 'Calculators', 'انجینئرنگ کیلکولیٹرز', 'इंजीनियरिंग कैलकुलेटर'),
              ),
              Tab(
                icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                text: _tr('بطاقة اللف وPDF', 'Data Card & PDF', 'وائنڈنگ کارڈ اور PDF', 'वाइंडिंग कार्ड और PDF'),
              ),
            ],
          ),
        ),
        drawer: const CustomAppDrawer(),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                children: [
                  // زر مساعد اللف الذكي البارز + زر البحث عن أسلاك اللف وورش الصيانة
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                    child: Column(
                      children: [
                        _buildAiAssistantBanner(isRtl),
                        const SizedBox(height: 10),
                        _buildPartsFinderButton(isRtl),
                      ],
                    ),
                  ),
                  Expanded(
                    child: TabBarView(
                      controller: _tabController,
                      children: [
                        _buildCalculatorsTab(isRtl),
                        _buildDataCardTab(isRtl),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAiAssistantBanner(bool isRtl) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_brandBlue, _brandBlueLight],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: _brandBlue.withValues(alpha: 0.22),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _openRewindingAiAssistant(isRtl),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.auto_awesome_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _tr(
                          'مساعد اللف الذكي (AI)',
                          'Smart Rewinding AI Assistant',
                          'اسمارٹ ریوائنڈنگ AI اسسٹنٹ',
                          'स्मार्ट रिवाइंडिंग AI सहायक',
                        ),
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _tr(
                          'اسأل عن خطوة اللف، بدائل الأسلاك، وتوصيلات المحركات',
                          'Ask about coil pitch, wire gauges & motor connections',
                          'کوائل پچ، تار کے متبادل اور موٹر کنکشن کے بارے میں پوچھیں',
                          'कॉइल पिच, वायर गेज और मोटर कनेक्शन के बारे में पूछें',
                        ),
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.white.withValues(alpha: 0.92),
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  isRtl
                      ? Icons.arrow_back_ios_new_rounded
                      : Icons.arrow_forward_ios_rounded,
                  color: Colors.white,
                  size: 14,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPartsFinderButton(bool isRtl) {
    final borderRadius = BorderRadius.circular(14);
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: borderRadius,
        border: Border.all(
          color: _brandBlue.withValues(alpha: 0.45),
          width: 1.2,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: borderRadius,
        child: InkWell(
          borderRadius: borderRadius,
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const ProcurementAndCompaniesScreen(
                  customPartQueryAr:
                      'أسلاك لف محركات نحاسية، رولمان بلي (بيرنج)، مكثفات، ورش لف محركات',
                  customPartQueryEn:
                      'Copper winding wire, motor bearings, capacitors, motor rewinding workshops',
                ),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _brandBlue.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.store_mall_directory_rounded,
                    color: _brandBlue,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _tr(
                          'البحث عن أسلاك اللف وورش الصيانة',
                          'Find Winding Wire & Repair Shops',
                          'وائنڈنگ وائر اور مرمت کی دکانیں تلاش کریں',
                          'वाइंडिंग वायर और मरम्मत की दुकानें खोजें',
                        ),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: _brandBlue,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _tr(
                          'تصفح محلات الأسلاك النحاسية، البيرنج، المكثفات وأكواد الخصم',
                          'Browse copper wire suppliers, bearings, capacitors & discount codes',
                          'تانبے کے تار، بیرنگ، کیپسیٹرز اور ڈسکاؤنٹ کوڈز دیکھیں',
                          'कॉपर वायर सप्लायर्स, बेयरिंग, कैपेसिटर और डिस्काउंट कोड देखें',
                        ),
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  isRtl
                      ? Icons.arrow_back_ios_new_rounded
                      : Icons.arrow_forward_ios_rounded,
                  color: _brandBlue,
                  size: 13,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════
  // التبويب الأول: الحاسبات الهندسية السريعة
  // ════════════════════════════════════════════════════════════════
  Widget _buildCalculatorsTab(bool isRtl) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildPitchCalculatorCard(isRtl),
          const SizedBox(height: 14),
          _buildWireCalculatorCard(isRtl),
          const SizedBox(height: 14),
          _buildCurrentCalculatorCard(isRtl),
        ],
      ),
    );
  }

  Widget _buildPitchCalculatorCard(bool isRtl) {
    final int slots = int.tryParse(_slotsCtrl.text.trim()) ?? 0;
    final double slotsPerPole = _poles > 0 ? slots / _poles : 0;
    final double q = (_poles * _phases) > 0 ? slots / (_poles * _phases) : 0;
    final int fullPitchSpan = slotsPerPole.round();
    final int fullPitchEnd = 1 + fullPitchSpan;
    final int shortPitchEnd = fullPitchEnd > 2 ? fullPitchEnd - 1 : fullPitchEnd;
    final int syncRpm50 = _poles > 0 ? (6000 ~/ _poles) : 0;
    final int syncRpm60 = _poles > 0 ? (7200 ~/ _poles) : 0;

    return _SectionCard(
      icon: Icons.linear_scale_rounded,
      title: _tr(
        '1. حاسبة خطوة اللف والمجاري',
        '1. Coil Pitch & Slots Calculator',
        '1. کوائل پچ اور سلاٹس کیلکولیٹر',
        '1. कॉइल पिच और स्लॉट कैलकुलेटर',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _buildNumberField(
                  controller: _slotsCtrl,
                  label: _tr('عدد المجاري (Slots)', 'Slots Count', 'سلاٹس کی تعداد', 'स्लॉट की संख्या'),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildDropdownField<int>(
                  label: _tr('عدد الأقطاب (Poles)', 'Poles', 'پولز کی تعداد', 'पोल की संख्या'),
                  value: _poles,
                  items: const [2, 4, 6, 8],
                  itemLabel: (p) => '$p ${_tr('أقطاب', 'Poles', 'پولز', 'पोल')}',
                  onChanged: (v) {
                    if (v != null) setState(() => _poles = v);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _buildDropdownField<int>(
            label: _tr('عدد الأوجه (Phases)', 'Phases', 'فیزز', 'फ़ेज़'),
            value: _phases,
            items: const [3, 1],
            itemLabel: (ph) => ph == 3
                ? _tr('3 فاز (Three-Phase)', '3-Phase', '3 فیز (Three-Phase)', '3-फ़ेज़ (Three-Phase)')
                : _tr('1 فاز (Single-Phase)', '1-Phase', '1 فیز (Single-Phase)', '1-फ़ेज़ (Single-Phase)'),
            onChanged: (v) {
              if (v != null) setState(() => _phases = v);
            },
          ),
          const SizedBox(height: 12),
          _ResultBox(
            children: [
              _ResultLine(
                label: _tr('المجاري لكل قطب (S/P)', 'Slots per Pole', 'فی پول سلاٹس (S/P)', 'प्रति पोल स्लॉट (S/P)'),
                value: slots > 0 ? slotsPerPole.toStringAsFixed(1) : '-',
              ),
              _ResultLine(
                label: _tr('مجاري/قطب/طور (q)', 'Slots/Pole/Phase (q)', 'سلاٹس/پول/فیز (q)', 'स्लॉट/पोल/फ़ेज़ (q)'),
                value: slots > 0 ? q.toStringAsFixed(2) : '-',
              ),
              _ResultLine(
                label: _tr('خطوة اللف الكاملة', 'Full Coil Pitch', 'مکمل کوائل پچ', 'पूर्ण कॉइल पिच'),
                value: slots > 0 ? '1 — $fullPitchEnd' : '-',
                highlight: true,
              ),
              _ResultLine(
                label: _tr('الخطوة المقترحة (خطوة قصيرة)', 'Short Pitch Option', 'شارٹ پچ آپشن', 'शॉर्ट पिच विकल्प'),
                value: slots > 0 ? '1 — $shortPitchEnd' : '-',
              ),
              _ResultLine(
                label: _tr('السرعة التزامنية (50/60 Hz)', 'Sync Speed (50/60 Hz)', 'ہم آہنگ رفتار (50/60 Hz)', 'सिंक स्पीड (50/60 Hz)'),
                value: '$syncRpm50 / $syncRpm60 RPM',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWireCalculatorCard(bool isRtl) {
    final double d = double.tryParse(_wireDiameterCtrl.text.trim()) ?? 0;
    final double area = d > 0 ? math.pi * math.pow(d / 2, 2) : 0;
    final double d2 = d > 0 ? d / math.sqrt(2) : 0;
    final double d3 = d > 0 ? d / math.sqrt(3) : 0;

    return _SectionCard(
      icon: Icons.cable_rounded,
      title: _tr(
        '2. حاسبة قطر ومساحة السلك والتوازي',
        '2. Wire Gauge, Area & Parallel Calculator',
        '2. تار کا قطر، رقبہ اور متوازی کیلکولیٹر',
        '2. वायर गेज, क्षेत्रफल और समानांतर कैलकुलेटर',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildNumberField(
            controller: _wireDiameterCtrl,
            label: _tr(
              'قطر السلك الأصلي (mm)',
              'Original Wire Diameter (mm)',
              'اصل تار کا قطر (mm)',
              'मूल तार का व्यास (mm)',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          _ResultBox(
            children: [
              _ResultLine(
                label: _tr('مساحة المقطع العرضي', 'Cross-Section Area', 'کراس سیکشن ایریا', 'क्रॉस-सेक्शन क्षेत्रफल'),
                value: d > 0 ? '${area.toStringAsFixed(3)} mm²' : '-',
                highlight: true,
              ),
              _ResultLine(
                label: _tr('البديل بسلكين على التوازي (×2)', '2 Parallel Strands (×2)', '2 متوازی تار (×2)', '2 समानांतर तार (×2)'),
                value: d > 0 ? '${d2.toStringAsFixed(2)} mm' : '-',
              ),
              _ResultLine(
                label: _tr('البديل بـ 3 أسلاك على التوازي (×3)', '3 Parallel Strands (×3)', '3 متوازی تار (×3)', '3 समानांतर तार (×3)'),
                value: d > 0 ? '${d3.toStringAsFixed(2)} mm' : '-',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentCalculatorCard(bool isRtl) {
    final double rawPower = double.tryParse(_powerCtrl.text.trim()) ?? 0;
    final double powerKw = _isHpUnit ? rawPower * 0.746 : rawPower;
    final double voltage = double.tryParse(_voltageCtrl.text.trim()) ?? 0;
    final double pf = (double.tryParse(_pfCtrl.text.trim()) ?? 0.85).clamp(0.1, 1.0);
    const double eta = 0.90;

    double current = 0;
    if (powerKw > 0 && voltage > 0) {
      if (_isThreePhase) {
        current = (powerKw * 1000) / (math.sqrt(3) * voltage * pf * eta);
      } else {
        current = (powerKw * 1000) / (voltage * pf * eta);
      }
    }

    return _SectionCard(
      icon: Icons.electric_meter_rounded,
      title: _tr(
        '3. حاسبة التيار الاسمي للمحرك',
        '3. Motor Rated Current Calculator',
        '3. موٹر ریٹیڈ کرنٹ کیلکولیٹر',
        '3. मोटर रेटेड करंट कैलकुलेटर',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                flex: 2,
                child: _buildNumberField(
                  controller: _powerCtrl,
                  label: _tr('القدرة', 'Power', 'پاور', 'पावर'),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildDropdownField<bool>(
                  label: _tr('الوحدة', 'Unit', 'یونٹ', 'इकाई'),
                  value: _isHpUnit,
                  items: const [false, true],
                  itemLabel: (hp) => hp ? 'HP' : 'kW',
                  onChanged: (v) {
                    if (v != null) setState(() => _isHpUnit = v);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 400) {
                return Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _buildNumberField(
                            controller: _voltageCtrl,
                            label: _tr('الجهد (V)', 'Voltage (V)', 'وولٹیج (V)', 'वोल्टेज (V)'),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildNumberField(
                            controller: _pfCtrl,
                            label: 'cos φ',
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _buildDropdownField<bool>(
                      label: _tr('الطور', 'Phase', 'فیز', 'फ़ेज़'),
                      value: _isThreePhase,
                      items: const [true, false],
                      itemLabel: (three) => three
                          ? _tr('3 فاز (Three-Phase)', '3-Phase', '3 فیز (Three-Phase)', '3-फ़ेज़ (Three-Phase)')
                          : _tr('1 فاز (Single-Phase)', '1-Phase', '1 فیز (Single-Phase)', '1-फ़ेज़ (Single-Phase)'),
                      onChanged: (v) {
                        if (v != null) setState(() => _isThreePhase = v);
                      },
                    ),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(
                    child: _buildNumberField(
                      controller: _voltageCtrl,
                      label: _tr('الجهد (V)', 'Voltage (V)', 'وولٹیج (V)', 'वोल्टेज (V)'),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildDropdownField<bool>(
                      label: _tr('الطور', 'Phase', 'فیز', 'फ़ेज़'),
                      value: _isThreePhase,
                      items: const [true, false],
                      itemLabel: (three) => three
                          ? _tr('3 فاز', '3-Phase', '3 فیز', '3-फ़ेज़')
                          : _tr('1 فاز', '1-Phase', '1 فیز', '1-फ़ेज़'),
                      onChanged: (v) {
                        if (v != null) setState(() => _isThreePhase = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildNumberField(
                      controller: _pfCtrl,
                      label: 'cos φ',
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          _ResultBox(
            children: [
              _ResultLine(
                label: _tr('القدرة المكافئة', 'Equivalent Power', 'مساوی پاور', 'समतुल्य पावर'),
                value: powerKw > 0 ? '${powerKw.toStringAsFixed(2)} kW' : '-',
              ),
              _ResultLine(
                label: _tr('التيار الاسمي المقدر (η=90%)', 'Rated Current (η=90%)', 'ریٹیڈ کرنٹ (η=90%)', 'रेटेड करंट (η=90%)'),
                value: current > 0 ? '${current.toStringAsFixed(2)} A' : '-',
                highlight: true,
              ),
              _ResultLine(
                label: _tr('ضبط الأوفرلود المقترح (1.05×)', 'Suggested Overload (1.05×)', 'تجویز کردہ اوورلوڈ (1.05×)', 'सुझावित ओवरलोड (1.05×)'),
                value: current > 0 ? '${(current * 1.05).toStringAsFixed(2)} A' : '-',
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════
  // التبويب الثاني: بطاقة بيانات اللف وتصدير PDF
  // ════════════════════════════════════════════════════════════════
  Widget _buildDataCardTab(bool isRtl) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: _SectionCard(
        icon: Icons.assignment_rounded,
        title: _tr(
          'بطاقة بيانات لف المحرك',
          'Motor Rewinding Data Card',
          'موٹر ریوائنڈنگ ڈیٹا کارڈ',
          'मोटर रिवाइंडिंग डेटा कार्ड',
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_savedCards.isNotEmpty) ...[
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String?>(
                      value: _savedCards.any((c) => c.id == _activeCardId) ? _activeCardId : null,
                      decoration: _inputDecoration(
                        _tr(
                          'البطاقات المحفوظة (${_savedCards.length})',
                          'Saved Cards (${_savedCards.length})',
                          'محفوظ کارڈز (${_savedCards.length})',
                          'सहेजे गए कार्ड (${_savedCards.length})',
                        ),
                      ),
                      style: const TextStyle(fontSize: 12.5, color: Color(0xFF1E293B), fontFamily: 'Tajawal'),
                      items: [
                        DropdownMenuItem<String?>(
                          value: null,
                          child: Text(_tr('+ بطاقة جديدة', '+ New Card', '+ نیا کارڈ', '+ नया कार्ड')),
                        ),
                        ..._savedCards.map(
                          (c) => DropdownMenuItem<String?>(
                            value: c.id,
                            child: Text(c.displayTitle(isRtl), overflow: TextOverflow.ellipsis),
                          ),
                        ),
                      ],
                      onChanged: (id) {
                        if (id == null) {
                          _startNewCard();
                        } else {
                          final found = _savedCards.firstWhere((c) => c.id == id);
                          setState(() => _applyCardToControllers(found));
                        }
                      },
                    ),
                  ),
                  if (_activeCardId != null) ...[
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: _tr('حذف البطاقة', 'Delete Card', 'کارڈ حذف کریں', 'कार्ड हटाएं'),
                      onPressed: () => _deleteActiveCard(isRtl),
                      icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
            ],
            _buildTextField(
              controller: _cardTitleCtrl,
              label: _tr('اسم / مرجع المحرك (للسجل)', 'Motor Name / Reference', 'موٹر کا نام / حوالہ', 'मोटर का नाम / संदर्भ'),
              hint: _tr('مثال: محرك مضخة خط الإنتاج 2', 'e.g., Line 2 Pump Motor', 'مثال: لائن 2 پمپ موٹر', 'उदा. लाइन 2 पंप मोटर'),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _buildTextField(
                    controller: _cardPowerCtrl,
                    label: _tr('القدرة (kW / HP)', 'Power (kW / HP)', 'پاور (kW / HP)', 'पावर (kW / HP)'),
                    hint: '7.5 kW / 10 HP',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildTextField(
                    controller: _cardVoltageCtrl,
                    label: _tr('الجهد (V)', 'Voltage (V)', 'وولٹیج (V)', 'वोल्टेज (V)'),
                    hint: '380V',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _buildTextField(
                    controller: _cardFreqCtrl,
                    label: _tr('التردد (Hz)', 'Frequency (Hz)', 'فریکوئنسی (Hz)', 'आवृत्ति (Hz)'),
                    hint: '50Hz',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildTextField(
                    controller: _cardRpmCtrl,
                    label: _tr('السرعة (RPM)', 'Speed (RPM)', 'رفتار (RPM)', 'गति (RPM)'),
                    hint: '1450',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _buildDropdownField<String>(
                    label: _tr('توصيلة الروزتة', 'Terminal Box', 'ٹرمینل باکس', 'टर्मिनल बॉक्स'),
                    value: _connectionType,
                    items: const [
                      'Delta (Δ)',
                      'Star (Y)',
                      'Star / Delta (Y/Δ)',
                      'Single-Phase (1~)',
                    ],
                    itemLabel: (v) => v,
                    onChanged: (v) {
                      if (v != null) setState(() => _connectionType = v);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildDropdownField<String>(
                    label: _tr('توصيل المجموعات', 'Group Link', 'گروپ کنکشن', 'ग्रुप लिंक'),
                    value: _groupConnectionType,
                    items: const ['Series', 'Parallel'],
                    itemLabel: (v) => v == 'Series'
                        ? _tr('توالي (Series)', 'Series', 'سیریز (Series)', 'सीरीज़ (Series)')
                        : _tr('توازي (Parallel)', 'Parallel', 'متوازی (Parallel)', 'समानांतर (Parallel)'),
                    onChanged: (v) {
                      if (v != null) setState(() => _groupConnectionType = v);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _buildTextField(
                    controller: _cardSlotsCtrl,
                    label: _tr('عدد المجاري', 'Slots', 'سلاٹس', 'स्लॉट'),
                    hint: '24',
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildTextField(
                    controller: _cardPitchCtrl,
                    label: _tr('خطوة اللف', 'Coil Pitch', 'کوائل پچ', 'कॉइल पिच'),
                    hint: '1-7',
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _buildTextField(
                    controller: _cardTurnsCtrl,
                    label: _tr('عدد اللفات', 'Turns', 'ٹرنز', 'टर्न'),
                    hint: '42',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildTextField(
                    controller: _cardWireCtrl,
                    label: _tr('قطر السلك (mm)', 'Wire (mm)', 'تار (mm)', 'तार (mm)'),
                    hint: '0.95 + 1.00',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _buildTextField(
              controller: _cardCopperCtrl,
              label: _tr('وزن النحاس (kg)', 'Copper Weight (kg)', 'تانبے کا وزن (kg)', 'तांबे का वजन (kg)'),
              hint: '4.8 kg',
            ),
            const SizedBox(height: 10),
            _buildTextField(
              controller: _cardNotesCtrl,
              label: _tr('ملاحظات الورشة', 'Workshop Notes', 'ورکشاپ نوٹس', 'वर्कशॉप नोट्स'),
              hint: _tr(
                'درجة العزل F، تم تبديل البيرنج الأمامي...',
                'Insulation class F, front bearing replaced...',
                'انسولیشن کلاس F، فرنٹ بیرنگ تبدیل کیا گیا...',
                'इंसुलेशन क्लास F, फ्रंट बेयरिंग बदला गया...',
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 16),
            _buildLiveWindingDiagramPreview(isRtl),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: _brandBlue,
                side: const BorderSide(color: _brandBlue),
                minimumSize: const Size.fromHeight(44),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () => _saveCurrentCard(isRtl),
              icon: const Icon(Icons.save_rounded, size: 19),
              label: Text(
                _tr('حفظ البطاقة في السجل', 'Save Card to History', 'کارڈ ریکارڈ میں محفوظ کریں', 'कार्ड इतिहास में सहेजें'),
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 10),
            Builder(
              builder: (btnCtx) => SizedBox(
                height: 48,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _brandBlue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: _isExportingPdf
                      ? null
                      : () => _exportMotorCardPdf(btnCtx, isRtl),
                  icon: _isExportingPdf
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.picture_as_pdf_rounded, size: 20),
                  label: Text(
                    _tr(
                      'تصدير ومشاركة بطاقة المحرك PDF',
                      'Export & Share Motor Card PDF',
                      'موٹر کارڈ PDF ایکسپورٹ اور شیئر کریں',
                      'मोटर कार्ड PDF निर्यात और साझा करें',
                    ),
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNumberField({
    required TextEditingController controller,
    required String label,
    ValueChanged<String>? onChanged,
  }) {
    return TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: onChanged,
      style: const TextStyle(fontSize: 13, color: Color(0xFF1E293B)),
      decoration: _inputDecoration(label),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    String? hint,
    int maxLines = 1,
    ValueChanged<String>? onChanged,
  }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      onChanged: onChanged,
      style: const TextStyle(fontSize: 13, color: Color(0xFF1E293B)),
      decoration: _inputDecoration(label, hint: hint),
    );
  }

  Widget _buildLiveWindingDiagramPreview(bool isRtl) {
    final int slots =
        (int.tryParse(_cardSlotsCtrl.text.trim()) ?? 24).clamp(6, 36);
    final int pitchSpan = _parsePitchSpan(_cardPitchCtrl.text, slots);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.schema_rounded, size: 17, color: _brandBlue),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _tr(
                    'مخطط لف المجاري والروزتة (معاينة حية)',
                    'Winding & Terminal Diagram (Live Preview)',
                    'وائنڈنگ اور ٹرمینل ڈایاگرام (لائیو پیش نظارہ)',
                    'वाइंडिंग और टर्मिनल आरेख (लाइव पूर्वावलोकन)',
                  ),
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E293B),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            _tr(
              'U (أحمر)  •  V (أزرق)  •  W (أخضر)  |  المجموعات: $_groupConnectionType',
              'U (Red)  •  V (Blue)  •  W (Green)  |  Groups: $_groupConnectionType',
              'U (سرخ)  •  V (نیلا)  •  W (سبز)  |  گروپس: $_groupConnectionType',
              'U (लाल)  •  V (नीला)  •  W (हरा)  |  समूह: $_groupConnectionType',
            ),
            style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 10),
          Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(
              height: 195,
              width: double.infinity,
              child: CustomPaint(
                painter: _WindingDiagramPainter(
                  slots: slots,
                  pitchSpan: pitchSpan,
                  connectionType: _connectionType,
                  groupConnection: _groupConnectionType,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  int _parsePitchSpan(String pitchText, int slots) {
    final nums = RegExp(r'\d+')
        .allMatches(pitchText)
        .map((m) => int.tryParse(m.group(0) ?? ''))
        .whereType<int>()
        .toList();
    if (nums.length >= 2) {
      return (nums[1] - nums[0]).abs().clamp(2, slots ~/ 2);
    }
    if (nums.length == 1) {
      return nums[0].clamp(2, slots ~/ 2);
    }
    return (slots ~/ 4).clamp(2, 12);
  }

  Widget _buildDropdownField<T>({
    required String label,
    required T value,
    required List<T> items,
    required String Function(T) itemLabel,
    required ValueChanged<T?> onChanged,
  }) {
    return DropdownButtonFormField<T>(
      value: value,
      decoration: _inputDecoration(label),
      style: const TextStyle(
        fontSize: 12.5,
        color: Color(0xFF1E293B),
        fontFamily: 'Tajawal',
      ),
      items: items
          .map(
            (item) => DropdownMenuItem<T>(
              value: item,
              child: Text(itemLabel(item)),
            ),
          )
          .toList(),
      onChanged: onChanged,
    );
  }

  InputDecoration _inputDecoration(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
      hintStyle: const TextStyle(fontSize: 11.5, color: Color(0xFF94A3B8)),
      filled: true,
      fillColor: const Color(0xFFF8FAFC),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: _brandBlue, width: 1.5),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget child;

  const _SectionCard({
    required this.icon,
    required this.title,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 19, color: _MotorRewindingScreenState._brandBlue),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E293B),
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 20, color: Color(0xFFF1F5F9)),
          child,
        ],
      ),
    );
  }
}

class _ResultBox extends StatelessWidget {
  final List<Widget> children;

  const _ResultBox({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(children: children),
    );
  }
}

class _ResultLine extends StatelessWidget {
  final String label;
  final String value;
  final bool highlight;

  const _ResultLine({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 11.5,
                color: Color(0xFF64748B),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
              color: highlight
                  ? _MotorRewindingScreenState._brandBlue
                  : const Color(0xFF1E293B),
            ),
          ),
        ],
      ),
    );
  }
}

class _WindingDiagramPainter extends CustomPainter {
  final int slots;
  final int pitchSpan;
  final String connectionType;
  final String groupConnection;

  const _WindingDiagramPainter({
    required this.slots,
    required this.pitchSpan,
    required this.connectionType,
    required this.groupConnection,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const Color phaseRed = Color(0xFFDC2626);
    const Color phaseBlue = Color(0xFF0F75BC);
    const Color phaseGreen = Color(0xFF059669);
    const Color darkText = Color(0xFF1E293B);
    const Color muted = Color(0xFF64748B);

    final double marginX = 12;
    final double usableW = size.width - marginX * 2;
    final double step = usableW / slots;
    final double slotTop = 58;
    final double slotHeight = 16;

    // 1) رسم أقواس خطوة اللف وتوصيل المجموعات
    for (int i = 0; i < slots; i++) {
      final int phase = (i ~/ 2) % 3;
      final Color phaseColor =
          phase == 0 ? phaseRed : (phase == 1 ? phaseBlue : phaseGreen);
      final int endIdx = i + pitchSpan;
      if (endIdx < slots) {
        final double x1 = marginX + (i + 0.5) * step;
        final double x2 = marginX + (endIdx + 0.5) * step;
        final double midX = (x1 + x2) / 2;
        final double arcTop = slotTop - 22 - (phase * 10);

        final path = Path()
          ..moveTo(x1, slotTop)
          ..quadraticBezierTo(midX, arcTop, x2, slotTop);
        canvas.drawPath(
          path,
          Paint()
            ..color = phaseColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4,
        );
      }

      // خطوط توصيل المجموعات السفلية (نهاية بنهاية للقطبية المتعاقبة)
      if (i % 4 == 1 && i + 3 < slots) {
        final double xStart = marginX + (i + 0.5) * step;
        final double xEnd = marginX + (i + 3 + 0.5) * step;
        final double linkY = slotTop + slotHeight + 18 + (phase * 4);
        final linkPaint = Paint()
          ..color = phaseColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = groupConnection == 'Parallel' ? 1.8 : 1.1;

        final linkPath = Path()
          ..moveTo(xStart, slotTop + slotHeight)
          ..lineTo(xStart, linkY)
          ..lineTo(xEnd, linkY)
          ..lineTo(xEnd, slotTop + slotHeight);
        canvas.drawPath(linkPath, linkPaint);
      }
    }

    // 2) رسم صف المجاري وأرقامها
    final int labelStep = slots > 18 ? 2 : 1;
    for (int i = 0; i < slots; i++) {
      final int phase = (i ~/ 2) % 3;
      final Color phaseColor =
          phase == 0 ? phaseRed : (phase == 1 ? phaseBlue : phaseGreen);
      final double x = marginX + i * step + 1.5;
      final double w = (step - 3).clamp(4.0, 16.0);

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, slotTop, w, slotHeight),
          const Radius.circular(2),
        ),
        Paint()..color = phaseColor,
      );

      if (i % labelStep == 0 || i == slots - 1) {
        _drawText(
          canvas,
          '${i + 1}',
          Offset(x + w / 2, slotTop + slotHeight + 2),
          const TextStyle(fontSize: 7.5, color: muted, fontWeight: FontWeight.w600),
          centerHoriz: true,
        );
      }
    }

    // 3) تسميات الأطراف U1-U2, V1-V2, W1-W2
    _drawText(
      canvas,
      'U1-U2 (Red)   •   V1-V2 (Blue)   •   W1-W2 (Green)',
      Offset(size.width / 2, slotTop + slotHeight + 34),
      const TextStyle(fontSize: 9, color: darkText, fontWeight: FontWeight.bold),
      centerHoriz: true,
    );

    // 4) مخطط الروزتة النهائي (Terminal Box) في الجزء السفلي
    final double boxTop = slotTop + slotHeight + 52;
    final double boxWidth = 150;
    final double boxLeft = (size.width - boxWidth) / 2;
    final double boxHeight = 60;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(boxLeft, boxTop, boxWidth, boxHeight),
        const Radius.circular(8),
      ),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(boxLeft, boxTop, boxWidth, boxHeight),
        const Radius.circular(8),
      ),
      Paint()
        ..color = const Color(0xFFCBD5E1)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    final xs = [boxLeft + 32, boxLeft + 75, boxLeft + 118];
    final double topRowY = boxTop + 20;
    final double botRowY = boxTop + 42;

    final bool isStar = connectionType.toLowerCase().contains('star') &&
        !connectionType.toLowerCase().contains('delta');
    final bool isDelta = connectionType.toLowerCase().contains('delta');

    final barPaint = Paint()
      ..color = phaseBlue
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;

    if (isStar) {
      canvas.drawLine(Offset(xs[0], topRowY), Offset(xs[2], topRowY), barPaint);
    } else if (isDelta) {
      for (final x in xs) {
        canvas.drawLine(Offset(x, topRowY), Offset(x, botRowY), barPaint);
      }
    }

    const topLabels = ['W2', 'U2', 'V2'];
    const botLabels = ['U1', 'V1', 'W1'];
    for (int i = 0; i < 3; i++) {
      canvas.drawCircle(Offset(xs[i], topRowY), 4.5, Paint()..color = darkText);
      canvas.drawCircle(Offset(xs[i], botRowY), 4.5, Paint()..color = darkText);
      _drawText(
        canvas,
        topLabels[i],
        Offset(xs[i], topRowY - 14),
        const TextStyle(fontSize: 8.5, color: darkText, fontWeight: FontWeight.bold),
        centerHoriz: true,
      );
      _drawText(
        canvas,
        botLabels[i],
        Offset(xs[i], botRowY + 5),
        const TextStyle(fontSize: 8.5, color: darkText, fontWeight: FontWeight.bold),
        centerHoriz: true,
      );
    }
  }

  void _drawText(
    Canvas canvas,
    String text,
    Offset pos,
    TextStyle style, {
    bool centerHoriz = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    final offset = centerHoriz ? Offset(pos.dx - tp.width / 2, pos.dy) : pos;
    tp.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _WindingDiagramPainter oldDelegate) {
    return oldDelegate.slots != slots ||
        oldDelegate.pitchSpan != pitchSpan ||
        oldDelegate.connectionType != connectionType ||
        oldDelegate.groupConnection != groupConnection;
  }
}
