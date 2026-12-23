import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  const ComprehensiveDesignScreen({Key? key}) : super(key: key);

  @override
  ConsumerState<ComprehensiveDesignScreen> createState() =>
      _ComprehensiveDesignScreenState();
}

class _ComprehensiveDesignScreenState
    extends ConsumerState<ComprehensiveDesignScreen>
    with SingleTickerProviderStateMixin {
  static const Color _brandBlue = Color(0xFF0F75BC);
  static const String _sessionsPrefsKey = 'dr_fix_design_sessions_v1';
  static const String _activeSessionIdKey = 'dr_fix_active_design_id_v1';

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

  Future<void> _loadSessions() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_sessionsPrefsKey);
      final activeId = prefs.getString(_activeSessionIdKey);

      List<EngineeringDesignSession> loaded = [];
      if (raw != null && raw.trim().isNotEmpty) {
        loaded = EngineeringDesignSession.decodeList(raw);
      }

      EngineeringDesignSession active;
      if (loaded.isEmpty) {
        active = EngineeringDesignSession.createDefault();
        loaded = [active];
        await prefs.setString(
            _sessionsPrefsKey, EngineeringDesignSession.encodeList(loaded));
        await prefs.setString(_activeSessionIdKey, active.id);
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
      await prefs.setString(
          _sessionsPrefsKey, EngineeringDesignSession.encodeList(_sessions));
      await prefs.setString(_activeSessionIdKey, updated.id);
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
            isRtl
                ? 'تمت إضافة نتيجة (${entry.calculatorName}) إلى مذكرة التصميم'
                : 'Added (${entry.calculatorName}) result to Design Memo',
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
                    isRtl
                        ? 'اكتمل الحد اليومي التجريبي (3/3)'
                        : 'Daily Guest Limit Reached (3/3)',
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
              isRtl
                  ? 'لقد استنفدت المحاولات الـ 3 المخصصة للوضع التجريبي لهذا اليوم. للتمتع بتصميم ذكي غير محدود، يرجى تسجيل الدخول.'
                  : 'You have reached your 3 daily guest AI attempts. Sign in or register for unlimited AI design.',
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
                child: Text(isRtl ? 'إغلاق' : 'Close', style: const TextStyle(color: Colors.grey)),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _brandBlue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                icon: const Icon(Icons.login_rounded, size: 16),
                label: Text(
                  isRtl ? 'تسجيل الدخول الآن' : 'Sign In Now',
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
        ? (isRtl ? 'لا توجد حسابات مضافة بعد' : 'No calculator results attached yet')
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

اللغة: ${isRtl ? 'العربية الهندسية الواضحة' : 'Clear Technical English'}.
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
              isRtl
                  ? 'تعذر توليد مذكرة التصميم حالياً. تحقق من الشبكة ومفتاح API.'
                  : 'Unable to generate design memo right now. Check network & API key.',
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
        sharePositionOrigin: origin,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red.shade700,
            content: Text(isRtl ? 'تعذر تصدير PDF: $e' : 'PDF export failed: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isExportingPdf = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isRtl = ref.watch(localeProvider).languageCode == 'ar';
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
                isRtl ? 'التصميم الهندسي الشامل' : 'Engineering Design',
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
              tooltip: isRtl ? 'تصميم جديد' : 'New Design',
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
              Tab(text: isRtl ? '1. الحاسبات الهندسية' : '1. Calculators'),
              Tab(text: isRtl ? '2. استوديو التصميم AI' : '2. AI Design Studio'),
              Tab(text: isRtl ? '3. المذكرة وPDF' : '3. Memo & PDF'),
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
                  isRtl ? 'ماذا تريد أن تصمم؟' : 'What would you like to design?',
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
                          : (isRtl ? 'جلسة تصميم' : 'Design Session');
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

    final formulaText = isRtl
        ? 'المعادلة: I = P/(√3·V·cosφ) | ΔV% = (k·I·L·ρ / (A·V))×100 | افتراض: cosφ=0.85، حد الهبوط 3%'
        : 'Formula: I = P/(√3·V·cosφ) | ΔV% = (k·I·L·ρ / (A·V))×100 | Assumes cosφ=0.85, 3% max drop';

    return _CalcCard(
      icon: Icons.cable_rounded,
      title: isRtl
          ? '1. حاسبة مقطع الكابل وهبوط الجهد والقاطع'
          : '1. Cable, Voltage Drop & Breaker Sizing',
      formulaNote: formulaText,
      onAddToMemo: () => _addCalcResultToMemo(
        DesignCalcEntry(
          id: 'CALC_${DateTime.now().millisecondsSinceEpoch}',
          calculatorName: isRtl ? 'حاسبة الكابل والقاطع' : 'Cable & Breaker Sizing',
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
            _numField(_cLoadKwCtrl, isRtl ? 'الحمل (kW)' : 'Load (kW)'),
            _numField(_cVoltageCtrl, isRtl ? 'الجهد (V)' : 'Voltage (V)'),
            _numField(_cLengthCtrl, isRtl ? 'الطول (m)' : 'Length (m)'),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _toggleDropdown<bool>(
                  label: isRtl ? 'الطور' : 'Phase',
                  value: _cThreePhase,
                  items: const [true, false],
                  itemLabel: (v) => v ? (isRtl ? '3 فاز' : '3-Phase') : (isRtl ? '1 فاز' : '1-Phase'),
                  onChanged: (v) => setState(() => _cThreePhase = v ?? true),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _toggleDropdown<bool>(
                  label: isRtl ? 'المعدن' : 'Conductor',
                  value: _cCopper,
                  items: const [true, false],
                  itemLabel: (v) => v ? (isRtl ? 'نحاس (Cu)' : 'Copper') : (isRtl ? 'ألومنيوم (Al)' : 'Aluminum'),
                  onChanged: (v) => setState(() => _cCopper = v ?? true),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _ResultBox(rows: [
            _ResultRow(isRtl ? 'التيار المحسوب' : 'Load Current', '${current.toStringAsFixed(1)} A'),
            _ResultRow(isRtl ? 'مقطع الكابل المقترح' : 'Suggested Cable', '$selectedArea mm²', highlight: true),
            _ResultRow(isRtl ? 'هبوط الجهد' : 'Voltage Drop', '${vDropPct.toStringAsFixed(2)} %'),
            _ResultRow(isRtl ? 'سعة القاطع المقترح' : 'Suggested Breaker', '$breaker A', highlight: true),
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

    final formulaText = isRtl
        ? 'المعادلة: BTU = (المساحة × معامل الحمل × معامل الارتفاع) + (الأشخاص × 600) | 1 Ton = 12,000 BTU/hr'
        : 'Formula: BTU = (Area × LoadFactor × HeightFactor) + (People × 600) | 1 Ton = 12,000 BTU/hr';

    return _CalcCard(
      icon: Icons.ac_unit_rounded,
      title: isRtl
          ? '2. حاسبة الأحمال الحرارية والتكييف (HVAC)'
          : '2. HVAC Cooling Load Calculator',
      formulaNote: formulaText,
      onAddToMemo: () => _addCalcResultToMemo(
        DesignCalcEntry(
          id: 'CALC_${DateTime.now().millisecondsSinceEpoch}',
          calculatorName: isRtl ? 'حاسبة التكييف HVAC' : 'HVAC Cooling Load',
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
            _numField(_hAreaCtrl, isRtl ? 'المساحة (m²)' : 'Area (m²)'),
            _numField(_hHeightCtrl, isRtl ? 'الارتفاع (m)' : 'Height (m)'),
            _numField(_hPeopleCtrl, isRtl ? 'الأشخاص' : 'People'),
          ),
          const SizedBox(height: 8),
          _toggleDropdown<String>(
            label: isRtl ? 'التعرض للشمس / العزل' : 'Sun Exposure / Insulation',
            value: _hExposure,
            items: const ['Low', 'Medium', 'High'],
            itemLabel: (v) => v == 'Low'
                ? (isRtl ? 'منخفض (عزل ممتاز)' : 'Low (Well Insulated)')
                : (v == 'High' ? (isRtl ? 'مرتفع (واجهة شمسية)' : 'High (Sun Exposed)') : (isRtl ? 'متوسط' : 'Medium')),
            onChanged: (v) => setState(() => _hExposure = v ?? 'Medium'),
          ),
          const SizedBox(height: 10),
          _ResultBox(rows: [
            _ResultRow(isRtl ? 'السعة الحرارية المطلوبة' : 'Cooling Capacity', '${btu.toStringAsFixed(0)} BTU/hr', highlight: true),
            _ResultRow(isRtl ? 'القدرة بالطن التبريدي' : 'Refrigeration Tons', '${tons.toStringAsFixed(2)} Ton', highlight: true),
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

    final formulaText = isRtl
        ? 'المعادلة: P_hyd = ρ·g·Q·H | P_motor = (P_hyd / η) × 1.15 | افتراض: ماء ρ=1000 kg/m³ وهامش أمان 15%'
        : 'Formula: P_hyd = ρ·g·Q·H | P_motor = (P_hyd / η) × 1.15 | Assumes water ρ=1000 kg/m³ & 15% margin';

    return _CalcCard(
      icon: Icons.water_drop_rounded,
      title: isRtl
          ? '3. حاسبة قدرة المضخات الهيدروليكية'
          : '3. Hydraulic Pump Power Calculator',
      formulaNote: formulaText,
      onAddToMemo: () => _addCalcResultToMemo(
        DesignCalcEntry(
          id: 'CALC_${DateTime.now().millisecondsSinceEpoch}',
          calculatorName: isRtl ? 'حاسبة المضخات' : 'Pump Power Sizing',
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
            _numField(_pFlowCtrl, isRtl ? 'التدفق (m³/h)' : 'Flow (m³/h)'),
            _numField(_pHeadCtrl, isRtl ? 'الرفع (m)' : 'Head (m)'),
            _numField(_pEffCtrl, isRtl ? 'الكفاءة (%)' : 'Eff (%)'),
          ),
          const SizedBox(height: 10),
          _ResultBox(rows: [
            _ResultRow(isRtl ? 'القدرة الهيدروليكية' : 'Hydraulic Power', '${hydKw.toStringAsFixed(2)} kW'),
            _ResultRow(isRtl ? 'قدرة المحرك الموصى بها' : 'Recommended Motor', '${motorKw.toStringAsFixed(2)} kW (${motorHp.toStringAsFixed(1)} HP)', highlight: true),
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
          calculatorName: isRtl ? 'حاسبة الطاقة الشمسية' : 'Solar PV Sizing',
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
              Expanded(child: _numField(_sDailyKwhCtrl, isRtl ? 'الاستهلاك (kWh/يوم)' : 'Daily kWh')),
              const SizedBox(width: 8),
              Expanded(child: _numField(_sSunHoursCtrl, isRtl ? 'ساعات الشمس' : 'Sun Hours')),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _numField(_sPanelWpCtrl, isRtl ? 'قدرة اللوح (Wp)' : 'Panel (Wp)')),
              const SizedBox(width: 8),
              Expanded(child: _numField(_sSysVoltCtrl, isRtl ? 'جهد البطاريات (V)' : 'System V')),
            ],
          ),
          const SizedBox(height: 10),
          _ResultBox(rows: [
            _ResultRow(isRtl ? 'القدرة الشمسية وعدد الألواح' : 'Array & Panels', '$panelCount × ${panelWp.toInt()}Wp (${requiredKwPeak.toStringAsFixed(2)} kWp)', highlight: true),
            _ResultRow(isRtl ? 'سعة الانفرتر المقترحة' : 'Inverter Size', '${inverterKw.toStringAsFixed(1)} kW'),
            _ResultRow(isRtl ? 'بنك البطاريات (ليثيوم 80% DoD)' : 'Battery Bank (80% DoD)', '${batteryKwh.toStringAsFixed(1)} kWh (${batteryAh.toStringAsFixed(0)} Ah)', highlight: true),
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
            title: isRtl ? 'استوديو التصميم الهندسي الذكي' : 'AI Engineering Design Studio',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  isRtl
                      ? 'الأكواد المرجعية للتخصص: ${discipline.referenceCodes.join(" • ")}'
                      : 'Discipline Reference Codes: ${discipline.referenceCodes.join(" • ")}',
                  style: const TextStyle(fontSize: 11, color: _brandBlue, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _briefCtrl,
                  maxLines: 3,
                  decoration: _inputDecoration(
                    isRtl
                        ? 'صف فكرة أو متطلبات التصميم بالتفصيل...'
                        : 'Describe your design idea & requirements...',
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
                      isRtl ? 'توليد مذكرة التصميم وقائمة BOM' : 'Generate Design Memo & BOM',
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _aiMemoCtrl,
                  maxLines: 8,
                  decoration: _inputDecoration(
                    isRtl ? 'مذكرة التصميم المولدة (قابلة للتعديل)' : 'Generated Design Memo (Editable)',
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
                    isRtl ? 'البحث عن المكونات والموردين' : 'Find Components & Suppliers',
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
            title: isRtl ? 'بيانات مذكرة التصميم' : 'Design Memo Metadata',
            child: Column(
              children: [
                TextField(
                  controller: _projectNameCtrl,
                  decoration: _inputDecoration(isRtl ? 'اسم المشروع / التصميم' : 'Project / Design Name'),
                  onChanged: (v) => _saveSession(session.copyWith(projectName: v)),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _designerNameCtrl,
                        decoration: _inputDecoration(isRtl ? 'اسم المصمم / المهندس' : 'Designer Name'),
                        onChanged: (v) => _saveSession(session.copyWith(designerName: v)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _versionCtrl,
                        decoration: _inputDecoration(isRtl ? 'الإصدار' : 'Version'),
                        onChanged: (v) => _saveSession(session.copyWith(version: v)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _notesCtrl,
                  maxLines: 3,
                  decoration: _inputDecoration(isRtl ? 'ملاحظات إضافية' : 'Additional Notes'),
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
                    isRtl
                        ? 'لم تضف أي حسابات بعد. استخدم زر "إضافة النتيجة إلى مذكرة التصميم" في التبويب الأول.'
                        : 'No calculations attached yet. Use "Add Result to Design Memo" in Tab 1.',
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
                  isRtl ? 'تصدير تقرير التصميم الهندسي PDF' : 'Export Engineering Design PDF',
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
              isRtl ? 'إضافة النتيجة إلى مذكرة التصميم' : 'Add Result to Design Memo',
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
