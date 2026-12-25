import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dr_fix/core/localization/app_translations.dart';
import 'package:dr_fix/data/models/design_disciplines_config.dart';
import 'package:dr_fix/data/models/engineering_design_model.dart';
import 'package:dr_fix/data/network/ai_api_service.dart';
import 'package:dr_fix/data/services/pdf_export_service.dart';
import 'package:dr_fix/main.dart';
import 'package:dr_fix/presentation/providers/auth_provider.dart';
import 'package:dr_fix/presentation/screens/login_screen.dart';
import 'package:dr_fix/presentation/screens/procurement_and_companies_screen.dart';
import 'package:dr_fix/presentation/widgets/custom_drawer.dart';

class ComprehensiveDesignScreen extends ConsumerStatefulWidget {
  final String? initialSessionId;
  const ComprehensiveDesignScreen({Key? key, this.initialSessionId}) : super(key: key);

  static String _resolveScope(String? uid) {
    if (uid != null && uid.trim().isNotEmpty) {
      if (uid.startsWith('GUEST_') || uid == 'GUEST_USER') return 'guest';
      return uid.trim();
    }
    if (Firebase.apps.isNotEmpty) {
      final current = FirebaseAuth.instance.currentUser?.uid;
      if (current != null && current.trim().isNotEmpty) return current.trim();
    }
    return 'guest';
  }

  static String _scopedSessionsKey(String? uid) =>
      'dr_fix_design_sessions_v1_${_resolveScope(uid)}';
  static String _scopedActiveIdKey(String? uid) =>
      'dr_fix_active_design_id_v1_${_resolveScope(uid)}';

  static Future<void> _migrateLegacy(SharedPreferences prefs, String? uid) async {
    final sKey = _scopedSessionsKey(uid);
    if (!prefs.containsKey(sKey) && prefs.containsKey('dr_fix_design_sessions_v1')) {
      final legacy = prefs.getString('dr_fix_design_sessions_v1');
      if (legacy != null && legacy.trim().isNotEmpty) {
        await prefs.setString(sKey, legacy);
      }
      await prefs.remove('dr_fix_design_sessions_v1');
    }
    final aKey = _scopedActiveIdKey(uid);
    if (!prefs.containsKey(aKey) && prefs.containsKey('dr_fix_active_design_id_v1')) {
      final legacyA = prefs.getString('dr_fix_active_design_id_v1');
      if (legacyA != null && legacyA.trim().isNotEmpty) {
        await prefs.setString(aKey, legacyA);
      }
      await prefs.remove('dr_fix_active_design_id_v1');
    }
  }

  static Future<List<EngineeringDesignSession>> loadSavedSessions({String? uid}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await _migrateLegacy(prefs, uid);
      final raw = prefs.getString(_scopedSessionsKey(uid));
      if (raw == null || raw.trim().isEmpty) return [];
      return EngineeringDesignSession.decodeList(raw);
    } catch (_) {
      return [];
    }
  }

  static Future<void> deleteSavedSession(String sessionId, {String? uid}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = await loadSavedSessions(uid: uid);
      list.removeWhere((s) => s.id == sessionId);
      await prefs.setString(_scopedSessionsKey(uid), EngineeringDesignSession.encodeList(list));
    } catch (_) {}
  }

  static Future<void> clearSavedSessions({String? uid}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_scopedSessionsKey(uid));
      await prefs.remove(_scopedActiveIdKey(uid));
    } catch (_) {}
  }

  @override
  ConsumerState<ComprehensiveDesignScreen> createState() =>
      _ComprehensiveDesignScreenState();
}

class _ComprehensiveDesignScreenState
    extends ConsumerState<ComprehensiveDesignScreen>
    with SingleTickerProviderStateMixin {
  static const Color _brandBlue = Color(0xFF0F75BC);

  late final TabController _tabController;

  List<EngineeringDesignSession> _sessions = [];
  EngineeringDesignSession? _activeSession;
  bool _isLoading = true;
  bool _isGeneratingAi = false;
  bool _isExportingPdf = false;

  // Session & Memo Controllers
  final _briefCtrl = TextEditingController();
  final _projectNameCtrl = TextEditingController();
  final _designerNameCtrl = TextEditingController();
  final _versionCtrl = TextEditingController();
  final _aiMemoCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  // Calc 1: Cable, Voltage Drop & Breaker
  final _cLoadKwCtrl = TextEditingController(text: '15');
  final _cVoltageCtrl = TextEditingController(text: '380');
  final _cLengthCtrl = TextEditingController(text: '45');
  bool _cThreePhase = true;
  bool _cCopper = true;

  // Calc 2: HVAC Cooling Load
  final _hAreaCtrl = TextEditingController(text: '60');
  final _hHeightCtrl = TextEditingController(text: '3.0');
  final _hPeopleCtrl = TextEditingController(text: '6');
  String _hExposure = 'Medium'; // Low, Medium, High

  // Calc 3: Hydraulic Pump Power
  final _pFlowCtrl = TextEditingController(text: '25');
  final _pHeadCtrl = TextEditingController(text: '40');
  final _pEffCtrl = TextEditingController(text: '70');

  // Calc 4: Solar PV Sizing
  final _sDailyKwhCtrl = TextEditingController(text: '18');
  final _sSunHoursCtrl = TextEditingController(text: '5.5');
  final _sPanelWpCtrl = TextEditingController(text: '550');
  final _sSysVoltCtrl = TextEditingController(text: '48');

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadSessions();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _briefCtrl.dispose();
    _projectNameCtrl.dispose();
    _designerNameCtrl.dispose();
    _versionCtrl.dispose();
    _aiMemoCtrl.dispose();
    _notesCtrl.dispose();
    _cLoadKwCtrl.dispose();
    _cVoltageCtrl.dispose();
    _cLengthCtrl.dispose();
    _hAreaCtrl.dispose();
    _hHeightCtrl.dispose();
    _hPeopleCtrl.dispose();
    _pFlowCtrl.dispose();
    _pHeadCtrl.dispose();
    _pEffCtrl.dispose();
    _sDailyKwhCtrl.dispose();
    _sSunHoursCtrl.dispose();
    _sPanelWpCtrl.dispose();
    _sSysVoltCtrl.dispose();
    super.dispose();
  }

  String? get _currentUid => ref.read(authProvider).user?.uid;

  Future<void> _loadSessions() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final uid = _currentUid;
      await ComprehensiveDesignScreen._migrateLegacy(prefs, uid);
      final sKey = ComprehensiveDesignScreen._scopedSessionsKey(uid);
      final aKey = ComprehensiveDesignScreen._scopedActiveIdKey(uid);
      final raw = prefs.getString(sKey);
      final activeId = widget.initialSessionId ?? prefs.getString(aKey);

      List<EngineeringDesignSession> loaded = [];
      if (raw != null && raw.trim().isNotEmpty) {
        loaded = EngineeringDesignSession.decodeList(raw);
      }

      EngineeringDesignSession active;
      if (loaded.isEmpty) {
        active = EngineeringDesignSession.createDefault();
        loaded = [active];
        await prefs.setString(sKey, EngineeringDesignSession.encodeList(loaded));
        await prefs.setString(aKey, active.id);
      } else {
        active = loaded.firstWhere(
          (s) => s.id == activeId,
          orElse: () => loaded.first,
        );
      }

      if (!mounted) return;
      setState(() {
        _sessions = loaded;
        _activeSession = active;
        _syncControllers(active);
        _isLoading = false;
      });
    } catch (_) {
      final fallback = EngineeringDesignSession.createDefault();
      if (!mounted) return;
      setState(() {
        _sessions = [fallback];
        _activeSession = fallback;
        _syncControllers(fallback);
        _isLoading = false;
      });
    }
  }

  void _syncControllers(EngineeringDesignSession s) {
    _briefCtrl.text = s.designBrief;
    _projectNameCtrl.text = s.projectName;
    _designerNameCtrl.text = s.designerName;
    _versionCtrl.text = s.version;
    _aiMemoCtrl.text = s.aiDesignMemo;
    _notesCtrl.text = s.notes;
  }

  Future<void> _saveSession(EngineeringDesignSession updated) async {
    setState(() {
      _activeSession = updated;
      final idx = _sessions.indexWhere((s) => s.id == updated.id);
      if (idx >= 0) {
        _sessions[idx] = updated;
      } else {
        _sessions.insert(0, updated);
      }
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final uid = _currentUid;
      await prefs.setString(
          ComprehensiveDesignScreen._scopedSessionsKey(uid),
          EngineeringDesignSession.encodeList(_sessions));
      await prefs.setString(
          ComprehensiveDesignScreen._scopedActiveIdKey(uid), updated.id);
    } catch (_) {}
  }

  Future<void> _createNewSession(bool isRtl) async {
    final fresh = EngineeringDesignSession.createDefault(
      name: isRtl
          ? 'تصميم جديد ${_sessions.length + 1}'
          : 'New Design ${_sessions.length + 1}',
    );
    await _saveSession(fresh);
    _syncControllers(fresh);
  }

  Future<void> _addCalcResultToMemo(DesignCalcEntry entry, bool isRtl) async {
    final s = _activeSession;
    if (s == null) return;
    final list = List<DesignCalcEntry>.from(s.calculatorResults)..add(entry);
    await _saveSession(s.copyWith(calculatorResults: list));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          backgroundColor: const Color(0xFF059669),
          content: Text(
            _tr(
              'تمت إضافة نتيجة (${entry.calculatorName}) إلى مذكرة التصميم',
              'Added (${entry.calculatorName}) result to Design Memo',
              '(${entry.calculatorName}) کا نتیجہ ڈیزائن میمو میں شامل کر دیا گیا',
              '(${entry.calculatorName}) का परिणाम डिज़ाइन मेमो में जोड़ा गया',
            ),
          ),
        ),
      );
    }
  }

  String _cleanMarkdownText(String raw) {
    return raw
        .replaceAll('```', '')
        .replaceAll(RegExp(r'^#{1,6}\s*', multiLine: true), '')
        .replaceAll('**', '')
        .replaceAll('__', '')
        .replaceAll(RegExp(r'^\*\s+', multiLine: true), '- ')
        .replaceAll('`', '')
        .trim();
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
                'لقد استنفدت المحاولات الـ 3 المخصصة للوضع التجريبي لهذا اليوم. للتمتع بتصميم ذكي غير محدود، يرجى تسجيل الدخول.',
                'You have reached your 3 daily guest AI attempts. Sign in or register for unlimited AI design.',
                'آپ نے آج کے 3 آزمائشی مواقع استعمال کر لیے ہیں۔ لامحدود AI ڈیزائن کے لیے سائن ان یا رجسٹر کریں۔',
                'आपने आज के लिए अपने 3 दैनिक अतिथि AI प्रयास पूरे कर लिए हैं। असीमित AI डिज़ाइन के लिए साइन इन या रजिस्टर करें।',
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
                child: Text(_tr('إغلاق', 'Close', 'بند کریں', 'बंद करें'), style: const TextStyle(color: Colors.grey)),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _brandBlue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                icon: const Icon(Icons.login_rounded, size: 16),
                label: Text(
                  _tr('تسجيل الدخول الآن', 'Sign In Now', 'ابھی سائن ان کریں', 'अभी साइन इन करें'),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, fontFamily: 'Tajawal'),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginScreen()));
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

  Future<void> _generateAiDesignMemo(bool isRtl) async {
    final s = _activeSession;
    if (s == null || _isGeneratingAi) return;

    final allowed = await _checkGuestQuotaAndIncrement(isRtl);
    if (!allowed || !mounted) return;

    setState(() => _isGeneratingAi = true);
    final discipline = findDesignDiscipline(s.disciplineId);
    final calcContext = s.calculatorResults.isEmpty
        ? _tr(
            'لا توجد حسابات مضافة بعد',
            'No calculator results attached yet',
            'ابھی تک کوئی حسابی نتیجہ منسلک نہیں کیا گیا',
            'अभी तक कोई कैलकुलेटर परिणाम संलग्न नहीं किया गया है',
          )
        : s.calculatorResults
            .map((c) => '- ${c.calculatorName}: ${c.resultSummary}')
            .join('\n');

    try {
      final groqKey = resolveEnvKey('GROQ_API_KEY', trackSuffix: 'DESIGN');
      final groqModel = (dotenv.env['GROQ_MODEL']?.trim().isNotEmpty == true)
          ? dotenv.env['GROQ_MODEL']!.trim()
          : 'llama-3.3-70b-versatile';
      final orKey = resolveEnvKey('OPENROUTER_API_KEY', trackSuffix: 'DESIGN');
      final orModel = (dotenv.env['OPENROUTER_MODEL']?.trim().isNotEmpty == true)
          ? dotenv.env['OPENROUTER_MODEL']!.trim()
          : 'openai/gpt-4o-mini';

      final lang = ref.read(localeProvider).languageCode;
      final targetLang = AppTr.t(
        lang,
        ar: 'العربية الهندسية الواضحة',
        en: 'Clear Technical English',
        ur: 'واضح تکنیکی اردو (Urdu)',
        hi: 'स्पष्ट तकनीकी हिंदी (Hindi)',
      );

      final prompt = '''
أنت كبير مهندسي التصميم في منصة Dr. Fix.
أعدّ مذكرة تصميم هندسي احترافية وعملية للمعطيات التالية:
- التخصص: ${discipline.name(isRtl)}
- الأكواد المرجعية: ${discipline.referenceCodes.join(', ')}
- وصف ما يريد المستخدم تصميمه: ${s.designBrief.isEmpty ? discipline.subTemplates.first.brief(isRtl) : s.designBrief}
- نتائج الحاسبات الهندسية المرفقة:
$calcContext

المطلوب بنص عادي منظم (بدون أي JSON أو رموز Markdown معقدة):
1. فكرة العمل والمفهوم الهندسي (Design Concept)
2. المواصفات الفنية ومعايير الاختيار (فصل واضح بين الحسابات الهندسية والافتراضات)
3. قائمة المكونات والمواد المبدئية (BOM)
4. الأكواد الهندسية المرجعية ومتطلبات السلامة.

اللغة: $targetLang.
''';

      String? result;
      if (groqKey.isNotEmpty) {
        try {
          final dio = Dio()
            ..options.connectTimeout = const Duration(seconds: 12)
            ..options.receiveTimeout = const Duration(seconds: 16);
          final res = await dio.post(
            'https://api.groq.com/openai/v1/chat/completions',
            options: Options(headers: {
              'Authorization': 'Bearer $groqKey',
              'Content-Type': 'application/json',
            }),
            data: {
              'model': groqModel,
              'messages': [
                {'role': 'user', 'content': prompt},
              ],
            },
          );
          result = res.data['choices']?[0]?['message']?['content']?.toString().trim();
        } catch (e) {
          debugPrint('Design AI Groq failed: $e');
        }
      }

      if ((result == null || result.isEmpty) && orKey.isNotEmpty) {
        final dio = Dio()
          ..options.connectTimeout = const Duration(seconds: 30)
          ..options.receiveTimeout = const Duration(seconds: 30);
        final res = await dio.post(
          'https://openrouter.ai/api/v1/chat/completions',
          options: Options(headers: {
            'Authorization': 'Bearer $orKey',
            'Content-Type': 'application/json',
            if (!kIsWeb) 'Referer': 'https://openrouter.ai/',
            'X-Title': 'Dr Fix Engineering Design Studio',
          }),
          data: {
            'model': orModel,
            'messages': [
              {'role': 'user', 'content': prompt},
            ],
          },
        );
        result = res.data['choices']?[0]?['message']?['content']?.toString().trim();
      }

      if (result != null && result.isNotEmpty && mounted) {
        final cleaned = _cleanMarkdownText(result);
        _aiMemoCtrl.text = cleaned;
        await _saveSession(s.copyWith(aiDesignMemo: cleaned));
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _tr(
                'تعذر توليد مذكرة التصميم حالياً. تحقق من الشبكة ومفتاح API.',
                'Unable to generate design memo right now. Check network & API key.',
                'اس وقت ڈیزائن میمو تیار نہیں ہو سکا۔ نیٹ ورک اور API کلید چیک کریں۔',
                'अभी डिज़ाइन मेमो जनरेट नहीं किया जा सका। नेटवर्क और API कुंजी जांचें।',
              ),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: Colors.red.shade700, content: Text('$e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isGeneratingAi = false);
    }
  }

  Future<void> _exportDesignPdf(BuildContext btnCtx, bool isRtl) async {
    final s = _activeSession;
    if (s == null || _isExportingPdf) return;
    setState(() => _isExportingPdf = true);

    try {
      final box = btnCtx.findRenderObject() as RenderBox?;
      final origin = box != null ? box.localToGlobal(Offset.zero) & box.size : null;
      await PdfExportService.exportAndShareEngineeringDesignReport(
        s,
        isRtl,
        langCode: ref.read(localeProvider).languageCode,
        sharePositionOrigin: origin,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red.shade700,
            content: Text(
              _tr(
                'تعذر تصدير PDF: $e',
                'PDF export failed: $e',
                'PDF ایکسپورٹ ناکام رہا: $e',
                'PDF निर्यात विफल रहा: $e',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isExportingPdf = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final lang = locale.languageCode;
    final bool isRtl = isRtlLocale(locale);
    final session = _activeSession;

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
                  Icons.architecture_rounded,
                  color: _brandBlue,
                  size: 18,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _tr(
                  'التصميم الهندسي الشامل',
                  'Engineering Design',
                  'جامع انجینئرنگ ڈیزائن',
                  'व्यापक इंजीनियरिंग डिज़ाइन',
                ),
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: _brandBlue,
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: _tr('تصميم جديد', 'New Design', 'نیا ڈیزائن', 'नया डिज़ाइन'),
              icon: const Icon(Icons.add_circle_outline_rounded, color: _brandBlue),
              onPressed: () => _createNewSession(isRtl),
            ),
          ],
          bottom: TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.center,
            labelColor: _brandBlue,
            unselectedLabelColor: const Color(0xFF64748B),
            indicatorColor: _brandBlue,
            indicatorWeight: 2.5,
            labelStyle: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              fontFamily: 'Tajawal',
            ),
            tabs: [
              Tab(text: _tr('1. الحاسبات الهندسية', '1. Calculators', '1. کیلکولیٹرز', '1. कैलकुलेटर')),
              Tab(text: _tr('2. استوديو التصميم AI', '2. AI Design Studio', '2. AI ڈیزائن اسٹوڈیو', '2. AI डिज़ाइन स्टूडियो')),
              Tab(text: _tr('3. المذكرة وPDF', '3. Memo & PDF', '3. میمو اور PDF', '3. मेमो और PDF')),
            ],
          ),
        ),
        drawer: const CustomAppDrawer(),
        body: _isLoading || session == null
            ? const Center(child: CircularProgressIndicator(color: _brandBlue))
            : SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: Column(
                      children: [
                        _buildDisciplinePromptHeader(session, isRtl),
                        Expanded(
                          child: TabBarView(
                            controller: _tabController,
                            children: [
                              _buildCalculatorsTab(isRtl),
                              _buildAiStudioTab(session, isRtl),
                              _buildMemoAndPdfTab(session, isRtl),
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

  Widget _buildDisciplinePromptHeader(EngineeringDesignSession session, bool isRtl) {
    final activeDiscipline = findDesignDiscipline(session.disciplineId);

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.help_outline_rounded, size: 18, color: _brandBlue),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _tr(
                    'ماذا تريد أن تصمم؟',
                    'What would you like to design?',
                    'آپ کیا ڈیزائن کرنا چاہتے ہیں؟',
                    'आप क्या डिज़ाइन करना चाहते हैं?',
                  ),
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1E293B),
                  ),
                ),
              ),
              if (_sessions.length > 1)
                DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: session.id,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: _brandBlue,
                      fontFamily: 'Tajawal',
                    ),
                    items: _sessions.map((s) {
                      final lbl = s.projectName.trim().isNotEmpty
                          ? s.projectName.trim()
                          : _tr('جلسة تصميم', 'Design Session', 'ڈیزائن سیشن', 'डिज़ाइन सत्र');
                      return DropdownMenuItem(value: s.id, child: Text(lbl));
                    }).toList(),
                    onChanged: (id) {
                      if (id == null) return;
                      final found = _sessions.firstWhere((s) => s.id == id);
                      setState(() {
                        _activeSession = found;
                        _syncControllers(found);
                      });
                    },
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: designDisciplines.map((d) {
              final selected = d.id == session.disciplineId;
              return ChoiceChip(
                selected: selected,
                selectedColor: _brandBlue.withValues(alpha: 0.14),
                backgroundColor: const Color(0xFFF8FAFC),
                side: BorderSide(
                  color: selected ? _brandBlue : const Color(0xFFE2E8F0),
                ),
                avatar: Icon(d.icon, size: 15, color: selected ? _brandBlue : d.color),
                label: Text(
                  d.name(isRtl),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: selected ? FontWeight.bold : FontWeight.w600,
                    color: selected ? _brandBlue : const Color(0xFF1E293B),
                  ),
                ),
                onSelected: (_) => _saveSession(session.copyWith(disciplineId: d.id)),
              );
            }).toList(),
          ),
          if (activeDiscipline.subTemplates.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: activeDiscipline.subTemplates.map((tpl) {
                return ActionChip(
                  backgroundColor: const Color(0xFFF1F5F9),
                  side: BorderSide.none,
                  label: Text(
                    tpl.title(isRtl),
                    style: const TextStyle(fontSize: 10.5, color: Color(0xFF334155)),
                  ),
                  onPressed: () {
                    final brief = tpl.brief(isRtl);
                    _briefCtrl.text = brief;
                    _saveSession(session.copyWith(
                      subTemplateTitle: tpl.title(isRtl),
                      designBrief: brief,
                    ));
                    _tabController.animateTo(1);
                  },
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  String get _lang => ref.read(localeProvider).languageCode;

  String _tr(String ar, String en, String ur, String hi) =>
      AppTr.t(_lang, ar: ar, en: en, ur: ur, hi: hi);

  // ════════════════════════════════════════════════════════════════
  // التبويب 1: الحاسبات الهندسية السريعة (Offline)
  // ════════════════════════════════════════════════════════════════
  Widget _buildCalculatorsTab(bool isRtl) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildCableCalculatorCard(isRtl),
          const SizedBox(height: 14),
          _buildHvacCalculatorCard(isRtl),
          const SizedBox(height: 14),
          _buildPumpCalculatorCard(isRtl),
          const SizedBox(height: 14),
          _buildSolarCalculatorCard(isRtl),
        ],
      ),
    );
  }

  Widget _buildCableCalculatorCard(bool isRtl) {
    final double kw = double.tryParse(_cLoadKwCtrl.text.trim()) ?? 0;
    final double v = double.tryParse(_cVoltageCtrl.text.trim()) ?? 380;
    final double len = double.tryParse(_cLengthCtrl.text.trim()) ?? 0;
    const double pf = 0.85;
    final double rho = _cCopper ? 0.0175 : 0.0282;

    final double current = (kw > 0 && v > 0)
        ? (_cThreePhase
            ? (kw * 1000) / (math.sqrt(3) * v * pf)
            : (kw * 1000) / (v * pf))
        : 0;

    // Pick standard cable cross section keeping voltage drop <= 3%
    const stdSizes = [1.5, 2.5, 4.0, 6.0, 10.0, 16.0, 25.0, 35.0, 50.0, 70.0, 95.0, 120.0];
    double selectedArea = stdSizes.last;
    double vDropPct = 0;
    for (final area in stdSizes) {
      final double ampacity = _cCopper ? area * 5.5 : area * 4.2;
      final double dv = v > 0
          ? ((_cThreePhase ? math.sqrt(3) : 2.0) * current * len * rho / area)
          : 0;
      final double pct = v > 0 ? (dv / v) * 100.0 : 0;
      if (ampacity >= current * 1.15 && pct <= 3.0) {
        selectedArea = area;
        vDropPct = pct;
        break;
      }
      selectedArea = area;
      vDropPct = pct;
    }

    const stdBreakers = [10, 16, 20, 25, 32, 40, 50, 63, 80, 100, 125, 160, 200, 250];
    final int breaker = stdBreakers.firstWhere(
      (b) => b >= current * 1.25,
      orElse: () => stdBreakers.last,
    );

    final formulaText = _tr(
      'المعادلة: I = P/(√3·V·cosφ) | ΔV% = (k·I·L·ρ / (A·V))×100 | افتراض: cosφ=0.85، حد الهبوط 3%',
      'Formula: I = P/(√3·V·cosφ) | ΔV% = (k·I·L·ρ / (A·V))×100 | Assumes cosφ=0.85, 3% max drop',
      'فارمولا: I = P/(√3·V·cosφ) | ΔV% = (k·I·L·ρ / (A·V))×100 | مفروضہ: cosφ=0.85، زیادہ سے زیادہ کمی 3%',
      'सूत्र: I = P/(√3·V·cosφ) | ΔV% = (k·I·L·ρ / (A·V))×100 | मान: cosφ=0.85, अधिकतम गिरावट 3%',
    );

    return _CalcCard(
      icon: Icons.cable_rounded,
      title: _tr(
        '1. حاسبة مقطع الكابل وهبوط الجهد والقاطع',
        '1. Cable, Voltage Drop & Breaker Sizing',
        '1. کیبل، وولٹیج ڈراپ اور بریکر کیلکولیٹر',
        '1. केबल, वोल्टेज ड्रॉप और ब्रेकर आकार',
      ),
      formulaNote: formulaText,
      onAddToMemo: () => _addCalcResultToMemo(
        DesignCalcEntry(
          id: 'CALC_${DateTime.now().millisecondsSinceEpoch}',
          calculatorName: _tr(
            'حاسبة الكابل والقاطع',
            'Cable & Breaker Sizing',
            'کیبل اور بریکر کیلکولیٹر',
            'केबल और ब्रेकर आकार',
          ),
          inputsSummary: '$kw kW, ${v.toInt()}V, ${len.toInt()}m, ${_cCopper ? "Cu" : "Al"}',
          formulaAndAssumptions: formulaText,
          resultSummary:
              'I=${current.toStringAsFixed(1)}A | Cable=${selectedArea}mm² | ΔV=${vDropPct.toStringAsFixed(2)}% | MCB/MCCB=${breaker}A',
          createdAt: DateTime.now().toIso8601String(),
        ),
        isRtl,
      ),
      isRtl: isRtl,
      child: Column(
        children: [
          _responsiveThreeFields(
            _numField(_cLoadKwCtrl, _tr('الحمل (kW)', 'Load (kW)', 'لوڈ (kW)', 'लोड (kW)')),
            _numField(_cVoltageCtrl, _tr('الجهد (V)', 'Voltage (V)', 'وولٹیج (V)', 'वोल्टेज (V)')),
            _numField(_cLengthCtrl, _tr('الطول (m)', 'Length (m)', 'لمبائی (m)', 'लंबाई (m)')),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _toggleDropdown<bool>(
                  label: _tr('الطور', 'Phase', 'فیز', 'फ़ेज़'),
                  value: _cThreePhase,
                  items: const [true, false],
                  itemLabel: (v) => v
                      ? _tr('3 فاز', '3-Phase', '3 فیز', '3-फ़ेज़')
                      : _tr('1 فاز', '1-Phase', '1 فیز', '1-फ़ेज़'),
                  onChanged: (v) => setState(() => _cThreePhase = v ?? true),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _toggleDropdown<bool>(
                  label: _tr('المعدن', 'Conductor', 'موصل', 'कंडक्टर'),
                  value: _cCopper,
                  items: const [true, false],
                  itemLabel: (v) => v
                      ? _tr('نحاس (Cu)', 'Copper', 'تانبا (Cu)', 'तांबा (Cu)')
                      : _tr('ألومنيوم (Al)', 'Aluminum', 'ایلومینیم (Al)', 'एल्यूमीनियम (Al)'),
                  onChanged: (v) => setState(() => _cCopper = v ?? true),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _ResultBox(rows: [
            _ResultRow(_tr('التيار المحسوب', 'Load Current', 'لوڈ کرنٹ', 'लोड करंट'), '${current.toStringAsFixed(1)} A'),
            _ResultRow(_tr('مقطع الكابل المقترح', 'Suggested Cable', 'تجویز کردہ کیبل', 'सुझाया गया केबल'), '$selectedArea mm²', highlight: true),
            _ResultRow(_tr('هبوط الجهد', 'Voltage Drop', 'وولٹیج ڈراپ', 'वोल्टेज ड्रॉप'), '${vDropPct.toStringAsFixed(2)} %'),
            _ResultRow(_tr('سعة القاطع المقترح', 'Suggested Breaker', 'تجویز کردہ بریکر', 'सुझाया गया ब्रेकर'), '$breaker A', highlight: true),
          ]),
        ],
      ),
    );
  }

  Widget _buildHvacCalculatorCard(bool isRtl) {
    final double area = double.tryParse(_hAreaCtrl.text.trim()) ?? 0;
    final double height = double.tryParse(_hHeightCtrl.text.trim()) ?? 3.0;
    final int people = int.tryParse(_hPeopleCtrl.text.trim()) ?? 0;
    final double factor = _hExposure == 'High' ? 800 : (_hExposure == 'Low' ? 550 : 650);
    final double heightMult = height > 3.0 ? (height / 3.0) : 1.0;

    final double btu = (area * factor * heightMult) + (people * 600);
    final double tons = btu / 12000.0;

    final formulaText = _tr(
      'المعادلة: BTU = (المساحة × معامل الحمل × معامل الارتفاع) + (الأشخاص × 600) | 1 Ton = 12,000 BTU/hr',
      'Formula: BTU = (Area × LoadFactor × HeightFactor) + (People × 600) | 1 Ton = 12,000 BTU/hr',
      'فارمولا: BTU = (رقبہ × لوڈ فیکٹر × اونچائی فیکٹر) + (افراد × 600) | 1 Ton = 12,000 BTU/hr',
      'सूत्र: BTU = (क्षेत्रफल × लोड फ़ैक्टर × ऊँचाई फ़ैक्टर) + (व्यक्ति × 600) | 1 Ton = 12,000 BTU/hr',
    );

    return _CalcCard(
      icon: Icons.ac_unit_rounded,
      title: _tr(
        '2. حاسبة الأحمال الحرارية والتكييف (HVAC)',
        '2. HVAC Cooling Load Calculator',
        '2. HVAC کولنگ لوڈ کیلکولیٹر',
        '2. HVAC कूलिंग लोड कैलकुलेटर',
      ),
      formulaNote: formulaText,
      onAddToMemo: () => _addCalcResultToMemo(
        DesignCalcEntry(
          id: 'CALC_${DateTime.now().millisecondsSinceEpoch}',
          calculatorName: _tr(
            'حاسبة التكييف HVAC',
            'HVAC Cooling Load',
            'HVAC کولنگ لوڈ',
            'HVAC कूलिंग लोड',
          ),
          inputsSummary: '${area}m², H=${height}m, $people ppl, $_hExposure',
          formulaAndAssumptions: formulaText,
          resultSummary: '${btu.toStringAsFixed(0)} BTU/hr (${tons.toStringAsFixed(2)} Ton)',
          createdAt: DateTime.now().toIso8601String(),
        ),
        isRtl,
      ),
      isRtl: isRtl,
      child: Column(
        children: [
          _responsiveThreeFields(
            _numField(_hAreaCtrl, _tr('المساحة (m²)', 'Area (m²)', 'رقبہ (m²)', 'क्षेत्रफल (m²)')),
            _numField(_hHeightCtrl, _tr('الارتفاع (m)', 'Height (m)', 'اونچائی (m)', 'ऊँचाई (m)')),
            _numField(_hPeopleCtrl, _tr('الأشخاص', 'People', 'افراد', 'व्यक्ति')),
          ),
          const SizedBox(height: 8),
          _toggleDropdown<String>(
            label: _tr('التعرض للشمس / العزل', 'Sun Exposure / Insulation', 'دھوپ / انسولیشن', 'धूप / इन्सुलेशन'),
            value: _hExposure,
            items: const ['Low', 'Medium', 'High'],
            itemLabel: (v) => v == 'Low'
                ? _tr('منخفض (عزل ممتاز)', 'Low (Well Insulated)', 'کم (بہترین انسولیشن)', 'कम (अच्छा इन्सुलेशन)')
                : (v == 'High'
                    ? _tr('مرتفع (واجهة شمسية)', 'High (Sun Exposed)', 'زیادہ (دھوپ والا رخ)', 'उच्च (धूप के संपर्क में)')
                    : _tr('متوسط', 'Medium', 'درمیانہ', 'मध्यम')),
            onChanged: (v) => setState(() => _hExposure = v ?? 'Medium'),
          ),
          const SizedBox(height: 10),
          _ResultBox(rows: [
            _ResultRow(_tr('السعة الحرارية المطلوبة', 'Cooling Capacity', 'کولنگ کی گنجائش', 'कूलिंग क्षमता'), '${btu.toStringAsFixed(0)} BTU/hr', highlight: true),
            _ResultRow(_tr('القدرة بالطن التبريدي', 'Refrigeration Tons', 'ریفریجریشن ٹن', 'रेफ्रिजरेशन टन'), '${tons.toStringAsFixed(2)} Ton', highlight: true),
          ]),
        ],
      ),
    );
  }

  Widget _buildPumpCalculatorCard(bool isRtl) {
    final double qM3h = double.tryParse(_pFlowCtrl.text.trim()) ?? 0;
    final double head = double.tryParse(_pHeadCtrl.text.trim()) ?? 0;
    final double effPct = (double.tryParse(_pEffCtrl.text.trim()) ?? 70).clamp(10, 98);
    final double qM3s = qM3h / 3600.0;
    final double hydKw = (1000 * 9.81 * qM3s * head) / 1000.0;
    final double shaftKw = hydKw / (effPct / 100.0);
    final double motorKw = shaftKw * 1.15; // 15% safety margin
    final double motorHp = motorKw / 0.746;

    final formulaText = _tr(
      'المعادلة: P_hyd = ρ·g·Q·H | P_motor = (P_hyd / η) × 1.15 | افتراض: ماء ρ=1000 kg/m³ وهامش أمان 15%',
      'Formula: P_hyd = ρ·g·Q·H | P_motor = (P_hyd / η) × 1.15 | Assumes water ρ=1000 kg/m³ & 15% margin',
      'فارمولا: P_hyd = ρ·g·Q·H | P_motor = (P_hyd / η) × 1.15 | مفروضہ: پانی ρ=1000 kg/m³ اور 15% مارجن',
      'सूत्र: P_hyd = ρ·g·Q·H | P_motor = (P_hyd / η) × 1.15 | मान: पानी ρ=1000 kg/m³ और 15% मार्जिन',
    );

    return _CalcCard(
      icon: Icons.water_drop_rounded,
      title: _tr(
        '3. حاسبة قدرة المضخات الهيدروليكية',
        '3. Hydraulic Pump Power Calculator',
        '3. ہائیڈرولک پمپ پاور کیلکولیٹر',
        '3. हाइड्रोलिक पंप पावर कैलकुलेटर',
      ),
      formulaNote: formulaText,
      onAddToMemo: () => _addCalcResultToMemo(
        DesignCalcEntry(
          id: 'CALC_${DateTime.now().millisecondsSinceEpoch}',
          calculatorName: _tr('حاسبة المضخات', 'Pump Power Sizing', 'پمپ پاور سائزنگ', 'पंप पावर साइज़िंग'),
          inputsSummary: 'Q=$qM3h m³/h, H=${head}m, η=$effPct%',
          formulaAndAssumptions: formulaText,
          resultSummary: 'Hyd=${hydKw.toStringAsFixed(2)}kW | Motor=${motorKw.toStringAsFixed(2)}kW (${motorHp.toStringAsFixed(1)} HP)',
          createdAt: DateTime.now().toIso8601String(),
        ),
        isRtl,
      ),
      isRtl: isRtl,
      child: Column(
        children: [
          _responsiveThreeFields(
            _numField(_pFlowCtrl, _tr('التدفق (m³/h)', 'Flow (m³/h)', 'بہاؤ (m³/h)', 'प्रवाह (m³/h)')),
            _numField(_pHeadCtrl, _tr('الرفع (m)', 'Head (m)', 'ہیڈ (m)', 'हेड (m)')),
            _numField(_pEffCtrl, _tr('الكفاءة (%)', 'Eff (%)', 'کارکردگی (%)', 'दक्षता (%)')),
          ),
          const SizedBox(height: 10),
          _ResultBox(rows: [
            _ResultRow(_tr('القدرة الهيدروليكية', 'Hydraulic Power', 'ہائیڈرولک پاور', 'हाइड्रोलिक पावर'), '${hydKw.toStringAsFixed(2)} kW'),
            _ResultRow(_tr('قدرة المحرك الموصى بها', 'Recommended Motor', 'تجویز کردہ موٹر', 'अनुशंसित मोटर'), '${motorKw.toStringAsFixed(2)} kW (${motorHp.toStringAsFixed(1)} HP)', highlight: true),
          ]),
        ],
      ),
    );
  }

  Widget _buildSolarCalculatorCard(bool isRtl) {
    final double dailyKwh = double.tryParse(_sDailyKwhCtrl.text.trim()) ?? 0;
    final double sunHrs = (double.tryParse(_sSunHoursCtrl.text.trim()) ?? 5.5).clamp(1.0, 12.0);
    final double panelWp = (double.tryParse(_sPanelWpCtrl.text.trim()) ?? 550).clamp(100, 1000);
    final double sysVolt = (double.tryParse(_sSysVoltCtrl.text.trim()) ?? 48).clamp(12, 480);

    // Account for 25% system losses
    final double requiredKwPeak = (dailyKwh / 0.75) / sunHrs;
    final int panelCount = ((requiredKwPeak * 1000) / panelWp).ceil();
    final double inverterKw = requiredKwPeak * 1.2;
    // 1 day autonomy at 80% DoD
    final double batteryKwh = (dailyKwh * 1.0) / 0.80;
    final double batteryAh = (batteryKwh * 1000) / sysVolt;

    final formulaText = isRtl
        ? 'المعادلة: kWp = (الاستهلاك / 0.75) / ساعات الشمس | البطاريات = الاستهلاك / 0.80 (عمق تفريغ DoD)'
        : 'Formula: kWp = (Daily kWh / 0.75) / SunHours | Battery = Daily kWh / 0.80 (80% DoD)';

    return _CalcCard(
      icon: Icons.solar_power_rounded,
      title: isRtl
          ? '4. حاسبة منظومة الطاقة الشمسية (Solar PV)'
          : '4. Solar PV System Calculator',
      formulaNote: formulaText,
      onAddToMemo: () => _addCalcResultToMemo(
        DesignCalcEntry(
          id: 'CALC_${DateTime.now().millisecondsSinceEpoch}',
          calculatorName: _tr(
            'حاسبة الطاقة الشمسية',
            'Solar PV Sizing',
            'سولر PV سائزنگ',
            'सोलर PV साइज़िंग',
          ),
          inputsSummary: '$dailyKwh kWh/day, ${sunHrs}h sun, ${panelWp}Wp, ${sysVolt}V',
          formulaAndAssumptions: formulaText,
          resultSummary: '$panelCount panels (${requiredKwPeak.toStringAsFixed(2)}kWp) | Inv=${inverterKw.toStringAsFixed(1)}kW | Bat=${batteryKwh.toStringAsFixed(1)}kWh (${batteryAh.toStringAsFixed(0)}Ah)',
          createdAt: DateTime.now().toIso8601String(),
        ),
        isRtl,
      ),
      isRtl: isRtl,
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: _numField(_sDailyKwhCtrl, _tr('الاستهلاك (kWh/يوم)', 'Daily kWh', 'روزانہ kWh', 'दैनिक kWh'))),
              const SizedBox(width: 8),
              Expanded(child: _numField(_sSunHoursCtrl, _tr('ساعات الشمس', 'Sun Hours', 'دھوپ کے گھنٹے', 'धूप के घंटे'))),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _numField(_sPanelWpCtrl, _tr('قدرة اللوح (Wp)', 'Panel (Wp)', 'پینل (Wp)', 'पैनल (Wp)'))),
              const SizedBox(width: 8),
              Expanded(child: _numField(_sSysVoltCtrl, _tr('جهد البطاريات (V)', 'System V', 'سسٹم V', 'सिस्टम V'))),
            ],
          ),
          const SizedBox(height: 10),
          _ResultBox(rows: [
            _ResultRow(_tr('القدرة الشمسية وعدد الألواح', 'Array & Panels', 'سولر صف اور پینلز', 'सोलर सरणी और पैनल'), '$panelCount × ${panelWp.toInt()}Wp (${requiredKwPeak.toStringAsFixed(2)} kWp)', highlight: true),
            _ResultRow(_tr('سعة الانفرتر المقترحة', 'Inverter Size', 'تجویز کردہ انورٹر', 'अनुशंसित इन्वर्टर'), '${inverterKw.toStringAsFixed(1)} kW'),
            _ResultRow(_tr('بنك البطاريات (ليثيوم 80% DoD)', 'Battery Bank (80% DoD)', 'بیٹری بینک (80% DoD)', 'बैटरी बैंक (80% DoD)'), '${batteryKwh.toStringAsFixed(1)} kWh (${batteryAh.toStringAsFixed(0)} Ah)', highlight: true),
          ]),
        ],
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════
  // التبويب 2: استوديو التصميم الهندسي الذكي (AI Design Studio)
  // ════════════════════════════════════════════════════════════════
  Widget _buildAiStudioTab(EngineeringDesignSession session, bool isRtl) {
    final discipline = findDesignDiscipline(session.disciplineId);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SectionShell(
            icon: Icons.auto_awesome_rounded,
            title: _tr(
              'استوديو التصميم الهندسي الذكي',
              'AI Engineering Design Studio',
              'AI انجینئرنگ ڈیزائن اسٹوڈیو',
              'AI इंजीनियरिंग डिज़ाइन स्टूडियो',
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _tr(
                    'الأكواد المرجعية للتخصص: ${discipline.referenceCodes.join(" • ")}',
                    'Discipline Reference Codes: ${discipline.referenceCodes.join(" • ")}',
                    'شعبے کے حوالہ جاتی کوڈز: ${discipline.referenceCodes.join(" • ")}',
                    'अनुशासन संदर्भ कोड: ${discipline.referenceCodes.join(" • ")}',
                  ),
                  style: const TextStyle(fontSize: 11, color: _brandBlue, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _briefCtrl,
                  maxLines: 3,
                  decoration: _inputDecoration(
                    _tr(
                      'صف فكرة أو متطلبات التصميم بالتفصيل...',
                      'Describe your design idea & requirements...',
                      'اپنے ڈیزائن کا خیال اور ضروریات تفصیل سے بیان کریں...',
                      'अपने डिज़ाइन का विचार और आवश्यकताएँ विस्तार से बताएं...',
                    ),
                  ),
                  onChanged: (v) => _saveSession(session.copyWith(designBrief: v)),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 46,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _brandBlue,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: _isGeneratingAi ? null : () => _generateAiDesignMemo(isRtl),
                    icon: _isGeneratingAi
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.auto_awesome_rounded, size: 18),
                    label: Text(
                      _tr(
                        'توليد مذكرة التصميم وقائمة BOM',
                        'Generate Design Memo & BOM',
                        'ڈیزائن میمو اور BOM تیار کریں',
                        'डिज़ाइन मेमो और BOM जनरेट करें',
                      ),
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _aiMemoCtrl,
                  maxLines: 8,
                  decoration: _inputDecoration(
                    _tr(
                      'مذكرة التصميم المولدة (قابلة للتعديل)',
                      'Generated Design Memo (Editable)',
                      'تیار کردہ ڈیزائن میمو (قابلِ تدوین)',
                      'जनरेट किया गया डिज़ाइन मेमो (संपादन योग्य)',
                    ),
                  ),
                  onChanged: (v) => _saveSession(session.copyWith(aiDesignMemo: v)),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF059669),
                    side: const BorderSide(color: Color(0xFF059669)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () {
                    final queryAr = session.designBrief.trim().isNotEmpty
                        ? session.designBrief.trim()
                        : 'مكونات ومعدات ${discipline.nameAr}';
                    final queryEn = session.designBrief.trim().isNotEmpty
                        ? session.designBrief.trim()
                        : '${discipline.nameEn} components & suppliers';
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ProcurementAndCompaniesScreen(
                          customPartQueryAr: queryAr,
                          customPartQueryEn: queryEn,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.store_mall_directory_rounded, size: 18),
                  label: Text(
                    _tr(
                      'البحث عن المكونات والموردين',
                      'Find Components & Suppliers',
                      'اجزاء اور سپلائرز تلاش کریں',
                      'घटक और आपूर्तिकर्ता खोजें',
                    ),
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════
  // التبويب 3: مذكرة التصميم وتصدير التقرير PDF
  // ════════════════════════════════════════════════════════════════
  Widget _buildMemoAndPdfTab(EngineeringDesignSession session, bool isRtl) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SectionShell(
            icon: Icons.edit_document,
            title: _tr(
              'بيانات مذكرة التصميم',
              'Design Memo Metadata',
              'ڈیزائن میمو کی تفصیلات',
              'डिज़ाइन मेमो विवरण',
            ),
            child: Column(
              children: [
                TextField(
                  controller: _projectNameCtrl,
                  decoration: _inputDecoration(
                    _tr('اسم المشروع / التصميم', 'Project / Design Name', 'پروجیکٹ / ڈیزائن کا نام', 'परियोजना / डिज़ाइन का नाम'),
                  ),
                  onChanged: (v) => _saveSession(session.copyWith(projectName: v)),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _designerNameCtrl,
                        decoration: _inputDecoration(
                          _tr('اسم المصمم / المهندس', 'Designer Name', 'ڈیزائنر / انجینئر کا نام', 'डिज़ाइनर / इंजीनियर का नाम'),
                        ),
                        onChanged: (v) => _saveSession(session.copyWith(designerName: v)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _versionCtrl,
                        decoration: _inputDecoration(
                          _tr('الإصدار', 'Version', 'ورژن', 'संस्करण'),
                        ),
                        onChanged: (v) => _saveSession(session.copyWith(version: v)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _notesCtrl,
                  maxLines: 3,
                  decoration: _inputDecoration(
                    _tr('ملاحظات إضافية', 'Additional Notes', 'اضافی نوٹس', 'अतिरिक्त नोट्स'),
                  ),
                  onChanged: (v) => _saveSession(session.copyWith(notes: v)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _SectionShell(
            icon: Icons.calculate_rounded,
            title: isRtl
                ? 'نتائج الحاسبات المضافة (${session.calculatorResults.length})'
                : 'Attached Calculations (${session.calculatorResults.length})',
            child: session.calculatorResults.isEmpty
                ? Text(
                    _tr(
                      'لم تضف أي حسابات بعد. استخدم زر "إضافة النتيجة إلى مذكرة التصميم" في التبويب الأول.',
                      'No calculations attached yet. Use "Add Result to Design Memo" in Tab 1.',
                      'ابھی تک کوئی حساب شامل نہیں کیا گیا۔ پہلے ٹیب میں "نتیجہ ڈیزائن میمو میں شامل کریں" استعمال کریں۔',
                      'अभी तक कोई गणना संलग्न नहीं की गई है। पहले टैब में "डिज़ाइन मेमो में परिणाम जोड़ें" का उपयोग करें।',
                    ),
                    style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  )
                : Column(
                    children: session.calculatorResults.map((c) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    c.calculatorName,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.bold,
                                      color: _brandBlue,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    c.resultSummary,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF1E293B),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    c.inputsSummary,
                                    style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Colors.redAccent),
                              onPressed: () {
                                final updated = session.calculatorResults
                                    .where((e) => e.id != c.id)
                                    .toList();
                                _saveSession(session.copyWith(calculatorResults: updated));
                              },
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
          ),
          const SizedBox(height: 16),
          Builder(
            builder: (btnCtx) => SizedBox(
              height: 50,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _brandBlue,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _isExportingPdf ? null : () => _exportDesignPdf(btnCtx, isRtl),
                icon: _isExportingPdf
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.picture_as_pdf_rounded, size: 20),
                label: Text(
                  _tr(
                    'تصدير تقرير التصميم الهندسي PDF',
                    'Export Engineering Design PDF',
                    'انجینئرنگ ڈیزائن PDF ایکسپورٹ کریں',
                    'इंजीनियरिंग डिज़ाइन PDF निर्यात करें',
                  ),
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _responsiveThreeFields(Widget f1, Widget f2, Widget f3) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 400) {
          return Column(
            children: [
              Row(
                children: [
                  Expanded(child: f1),
                  const SizedBox(width: 8),
                  Expanded(child: f2),
                ],
              ),
              const SizedBox(height: 8),
              f3,
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: f1),
            const SizedBox(width: 8),
            Expanded(child: f2),
            const SizedBox(width: 8),
            Expanded(child: f3),
          ],
        );
      },
    );
  }

  Widget _numField(TextEditingController ctrl, String label) {
    return TextField(
      controller: ctrl,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: (_) => setState(() {}),
      style: const TextStyle(fontSize: 13, color: Color(0xFF1E293B)),
      decoration: _inputDecoration(label),
    );
  }

  Widget _toggleDropdown<T>({
    required String label,
    required T value,
    required List<T> items,
    required String Function(T) itemLabel,
    required ValueChanged<T?> onChanged,
  }) {
    return DropdownButtonFormField<T>(
      value: value,
      decoration: _inputDecoration(label),
      style: const TextStyle(fontSize: 12.5, color: Color(0xFF1E293B), fontFamily: 'Tajawal'),
      items: items.map((e) => DropdownMenuItem<T>(value: e, child: Text(itemLabel(e)))).toList(),
      onChanged: onChanged,
    );
  }

  InputDecoration _inputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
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

class _SectionShell extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget child;

  const _SectionShell({required this.icon, required this.title, required this.child});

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
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 19, color: _ComprehensiveDesignScreenState._brandBlue),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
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

class _CalcCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String formulaNote;
  final VoidCallback onAddToMemo;
  final bool isRtl;
  final Widget child;

  const _CalcCard({
    required this.icon,
    required this.title,
    required this.formulaNote,
    required this.onAddToMemo,
    required this.isRtl,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return _SectionShell(
      icon: icon,
      title: title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          child,
          const SizedBox(height: 8),
          Text(
            formulaNote,
            style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B), height: 1.4),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: _ComprehensiveDesignScreenState._brandBlue,
              side: const BorderSide(color: _ComprehensiveDesignScreenState._brandBlue),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: onAddToMemo,
            icon: const Icon(Icons.playlist_add_rounded, size: 18),
            label: Text(
              AppTr.t(
                Localizations.localeOf(context).languageCode,
                ar: 'إضافة النتيجة إلى مذكرة التصميم',
                en: 'Add Result to Design Memo',
                ur: 'نتیجہ ڈیزائن میمو میں شامل کریں',
                hi: 'डिज़ाइन मेमो में परिणाम जोड़ें',
              ),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultRow {
  final String label;
  final String value;
  final bool highlight;

  const _ResultRow(this.label, this.value, {this.highlight = false});
}

class _ResultBox extends StatelessWidget {
  final List<_ResultRow> rows;

  const _ResultBox({required this.rows});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: rows.map((r) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    r.label,
                    style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B), fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  r.value,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: r.highlight
                        ? _ComprehensiveDesignScreenState._brandBlue
                        : const Color(0xFF1E293B),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}
