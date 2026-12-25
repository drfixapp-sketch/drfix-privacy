import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dr_fix/core/localization/app_translations.dart';
import 'package:dr_fix/data/models/engineering_project_model.dart';
import 'package:dr_fix/data/network/ai_api_service.dart';
import 'package:dr_fix/data/services/pdf_export_service.dart';
import 'package:dr_fix/data/services/project_storage_service.dart';
import 'package:dr_fix/main.dart';
import 'package:dr_fix/presentation/providers/auth_provider.dart';
import 'package:dr_fix/presentation/screens/login_screen.dart';
import 'package:dr_fix/presentation/screens/procurement_and_companies_screen.dart';
import 'package:dr_fix/presentation/widgets/custom_drawer.dart';

class EngineeringProjectsScreen extends ConsumerStatefulWidget {
  final String? initialProjectId;
  const EngineeringProjectsScreen({Key? key, this.initialProjectId}) : super(key: key);

  @override
  ConsumerState<EngineeringProjectsScreen> createState() =>
      _EngineeringProjectsScreenState();
}

class _EngineeringProjectsScreenState
    extends ConsumerState<EngineeringProjectsScreen>
    with SingleTickerProviderStateMixin {
  static const Color _brandBlue = Color(0xFF0F75BC);
  static const Color _brandBlueLight = Color(0xFF1988D8);

  late final TabController _tabController;
  final ImagePicker _imagePicker = ImagePicker();

  List<EngineeringProjectModel> _projects = [];
  EngineeringProjectModel? _activeProject;
  bool _isLoading = true;
  bool _isGeneratingAi = false;
  bool _isExportingPdf = false;

  // Controllers synced with active project
  final _nameCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _engineerCtrl = TextEditingController();
  final _versionCtrl = TextEditingController();
  final _studyCtrl = TextEditingController();

  final _materialsCtrl = TextEditingController();
  final _laborCtrl = TextEditingController();
  final _equipmentCtrl = TextEditingController();
  final _contingencyCtrl = TextEditingController();
  final _dailyHoursCtrl = TextEditingController();
  final _weeklyDaysCtrl = TextEditingController();
  final _teamSizeCtrl = TextEditingController();
  final _manHoursCtrl = TextEditingController();
  final _estDaysCtrl = TextEditingController();
  final _actDaysCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _loadInitialProjects();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _nameCtrl.dispose();
    _locationCtrl.dispose();
    _engineerCtrl.dispose();
    _versionCtrl.dispose();
    _studyCtrl.dispose();
    _materialsCtrl.dispose();
    _laborCtrl.dispose();
    _equipmentCtrl.dispose();
    _contingencyCtrl.dispose();
    _dailyHoursCtrl.dispose();
    _weeklyDaysCtrl.dispose();
    _teamSizeCtrl.dispose();
    _manHoursCtrl.dispose();
    _estDaysCtrl.dispose();
    _actDaysCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadInitialProjects() async {
    final loaded = await ProjectStorageService.loadProjects();
    final activeId = widget.initialProjectId ?? await ProjectStorageService.loadActiveProjectId();

    List<EngineeringProjectModel> list = loaded;
    EngineeringProjectModel active;
    if (list.isEmpty) {
      active = EngineeringProjectModel.createDefault();
      list = [active];
      await ProjectStorageService.saveProjects(list);
      await ProjectStorageService.saveActiveProjectId(active.id);
    } else {
      active = list.firstWhere(
        (p) => p.id == activeId,
        orElse: () => list.first,
      );
    }

    if (!mounted) return;
    setState(() {
      _projects = list;
      _activeProject = active;
      _syncControllersFromProject(active);
      _isLoading = false;
    });
  }

  void _syncControllersFromProject(EngineeringProjectModel p) {
    _nameCtrl.text = p.name;
    _locationCtrl.text = p.location;
    _engineerCtrl.text = p.leadEngineer;
    _versionCtrl.text = p.version;
    _studyCtrl.text = p.aiStudyText;
    _materialsCtrl.text = p.materialsCost > 0 ? p.materialsCost.toString() : '';
    _laborCtrl.text = p.laborCost > 0 ? p.laborCost.toString() : '';
    _equipmentCtrl.text = p.equipmentCost > 0 ? p.equipmentCost.toString() : '';
    _contingencyCtrl.text = p.contingencyPercent.toString();
    _dailyHoursCtrl.text = p.dailyHours.toString();
    _weeklyDaysCtrl.text = p.weeklyDays.toString();
    _teamSizeCtrl.text = p.teamSize.toString();
    _manHoursCtrl.text = p.totalManHours.toStringAsFixed(0);
    _estDaysCtrl.text = p.estimatedDays.toString();
    _actDaysCtrl.text = p.actualDays.toString();
  }

  /// تنظيف علامات Markdown الخام من مخرجات الذكاء الاصطناعي لعرض نظيف ومرتب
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

  Future<void> _updateActiveProject(EngineeringProjectModel updated) async {
    setState(() {
      _activeProject = updated;
      final idx = _projects.indexWhere((p) => p.id == updated.id);
      if (idx >= 0) {
        _projects[idx] = updated;
      } else {
        _projects.insert(0, updated);
      }
    });
    await ProjectStorageService.upsertProject(updated);
  }

  String get _lang => ref.read(localeProvider).languageCode;

  String _tr(String ar, String en, String ur, String hi) =>
      AppTr.t(_lang, ar: ar, en: en, ur: ur, hi: hi);

  Future<void> _createNewProject(bool isRtl) async {
    final fresh = EngineeringProjectModel.createDefault(
      name: _tr(
        'مشروع جديد ${_projects.length + 1}',
        'New Project ${_projects.length + 1}',
        'نیا پروجیکٹ ${_projects.length + 1}',
        'नई परियोजना ${_projects.length + 1}',
      ),
    );
    await _updateActiveProject(fresh);
    _syncControllersFromProject(fresh);
  }

  Future<void> _deleteCurrentProject(bool isRtl) async {
    final current = _activeProject;
    if (current == null) return;
    final remaining = await ProjectStorageService.deleteProject(current.id);
    EngineeringProjectModel next;
    if (remaining.isEmpty) {
      next = EngineeringProjectModel.createDefault();
      await ProjectStorageService.upsertProject(next);
      _projects = [next];
    } else {
      _projects = remaining;
      next = remaining.first;
      await ProjectStorageService.saveActiveProjectId(next.id);
    }
    if (!mounted) return;
    setState(() {
      _activeProject = next;
      _syncControllersFromProject(next);
    });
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
                  ? 'لقد استنفدت الفحوصات الـ 3 المخصصة للوضع التجريبي لهذا اليوم. للتمتع بإنشاء دراسات ذكية غير محدودة، يرجى تسجيل الدخول.'
                  : 'You have reached your 3 daily guest AI attempts. Sign in or register for unlimited engineering studies.',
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

  Future<void> _generateAiProjectStudy(bool isRtl) async {
    final p = _activeProject;
    if (p == null || _isGeneratingAi) return;

    final allowed = await _checkGuestQuotaAndIncrement(isRtl);
    if (!allowed || !mounted) return;

    setState(() => _isGeneratingAi = true);

    try {
      final groqKey = resolveEnvKey('GROQ_API_KEY', trackSuffix: 'PROJECTS');
      final groqModel = (dotenv.env['GROQ_MODEL']?.trim().isNotEmpty == true)
          ? dotenv.env['GROQ_MODEL']!.trim()
          : 'llama-3.3-70b-versatile';
      final orKey = resolveEnvKey('OPENROUTER_API_KEY', trackSuffix: 'PROJECTS');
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
أنت مدير مشاريع هندسية ومهندس تخطيط لدى Dr. Fix.
أعدّ دراسة هندسية موجزة وعملية للمشروع التالي:
- اسم المشروع: ${p.name.isEmpty ? 'مشروع هندسي' : p.name}
- القطاع: ${p.sector.label(isRtl)}
- الموقع: ${p.location.isEmpty ? 'غير محدد' : p.location}

المطلوب بنقاط منظمة وواضحة (بدون JSON):
1. نطاق العمل (Scope of Work)
2. هيكل تجزئة العمل (WBS) مقسّم إلى 3 مراحل
3. متطلبات السلامة المهنية والبيئية (HSE)
4. أهم 5 بنود مقترحة لجدول الكميات (BOQ) مع الوحدة.

اللغة المطلوبة: $targetLang.
''';

      String? result;
      if (groqKey.isNotEmpty) {
        try {
          final dio = Dio()
            ..options.connectTimeout = const Duration(seconds: 12)
            ..options.receiveTimeout = const Duration(seconds: 15);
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
          debugPrint('Projects AI Groq failed: $e');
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
            'X-Title': 'Dr Fix Engineering Projects',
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
        final cleanedStudy = _cleanMarkdownText(result);
        _studyCtrl.text = cleanedStudy;
        await _updateActiveProject(p.copyWith(aiStudyText: cleanedStudy));
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isRtl
                  ? 'تعذر توليد الدراسة حالياً، تحقق من اتصال الإنترنت ومفتاح API.'
                  : 'Unable to generate study right now. Check network & API key.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red.shade700,
            content: Text(_tr('حدث خطأ: $e', 'Error: $e', 'خرابی: $e', 'त्रुटि: $e')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isGeneratingAi = false);
    }
  }

  Future<void> _exportProjectPdf(BuildContext btnCtx, bool isRtl) async {
    final p = _activeProject;
    if (p == null || _isExportingPdf) return;
    setState(() => _isExportingPdf = true);

    try {
      final box = btnCtx.findRenderObject() as RenderBox?;
      final origin = box != null ? box.localToGlobal(Offset.zero) & box.size : null;
      await PdfExportService.exportAndShareEngineeringProjectReport(
        p,
        isRtl,
        langCode: ref.read(localeProvider).languageCode,
        sharePositionOrigin: origin,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red.shade700,
            content: Text(_tr('تعذر تصدير التقرير: $e', 'PDF export failed: $e', 'PDF ایکسپورٹ ناکام رہا: $e', 'PDF निर्यात विफल रहा: $e')),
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
    final project = _activeProject;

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
                  Icons.precision_manufacturing_rounded,
                  color: _brandBlue,
                  size: 18,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                AppTr.t(
                  lang,
                  ar: 'المشاريع الهندسية',
                  en: 'Engineering Projects',
                  ur: 'انجینئرنگ پروجیکٹس',
                  hi: 'इंजीनियरिंग प्रोजेक्ट्स',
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
              Tab(text: _tr('1. المشروع', '1. Setup', '1. سیٹ اپ', '1. सेटअप')),
              Tab(text: _tr('2. الدراسة وBOQ', '2. Scope & BOQ', '2. اسکوپ اور BOQ', '2. स्कोप और BOQ')),
              Tab(text: _tr('3. الميزانية والمدة', '3. Budget & Time', '3. بجٹ اور وقت', '3. बजट और समय')),
              Tab(text: _tr('4. الفحص والتسليم', '4. QA & PDF', '4. معیار اور PDF', '4. गुणवत्ता और PDF')),
            ],
          ),
        ),
        drawer: const CustomAppDrawer(),
        body: _isLoading || project == null
            ? const Center(child: CircularProgressIndicator(color: _brandBlue))
            : SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: Column(
                      children: [
                        _buildProjectHeaderBar(project, isRtl),
                        Expanded(
                          child: TabBarView(
                            controller: _tabController,
                            children: [
                              _buildSetupTab(project, isRtl),
                              _buildStudyAndBoqTab(project, isRtl),
                              _buildBudgetAndTimelineTab(project, isRtl),
                              _buildExecutionAndHandoverTab(project, isRtl),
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

  Widget _buildProjectHeaderBar(EngineeringProjectModel project, bool isRtl) {
    final progress = project.calculateProgress();
    final int pct = (progress * 100).round();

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
              Expanded(
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: project.id,
                    isExpanded: true,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1E293B),
                      fontFamily: 'Tajawal',
                    ),
                    items: _projects.map((p) {
                      final label = p.name.trim().isNotEmpty
                          ? p.name.trim()
                          : _tr('مشروع بدون اسم', 'Untitled Project', 'بے نام پروجیکٹ', 'शीर्षकहीन परियोजना');
                      return DropdownMenuItem<String>(
                        value: p.id,
                        child: Text(label, overflow: TextOverflow.ellipsis),
                      );
                    }).toList(),
                    onChanged: (id) {
                      if (id == null) return;
                      final found = _projects.firstWhere((p) => p.id == id);
                      setState(() {
                        _activeProject = found;
                        _syncControllersFromProject(found);
                      });
                      ProjectStorageService.saveActiveProjectId(found.id);
                    },
                  ),
                ),
              ),
              IconButton(
                tooltip: _tr('مشروع جديد', 'New Project', 'نیا پروجیکٹ', 'नई परियोजना'),
                icon: const Icon(Icons.add_circle_outline_rounded, color: _brandBlue),
                onPressed: () => _createNewProject(isRtl),
              ),
              IconButton(
                tooltip: _tr('حذف المشروع', 'Delete Project', 'پروجیکٹ حذف کریں', 'परियोजना हटाएं'),
                icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
                onPressed: () => _deleteCurrentProject(isRtl),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _tr('نسبة إنجاز المشروع', 'Project Completion', 'پروجیکٹ کی تکمیل', 'परियोजना पूर्णता'),
                style: const TextStyle(fontSize: 11, color: Color(0xFF64748B), fontWeight: FontWeight.w600),
              ),
              Text(
                '$pct%',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: _brandBlue),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: const Color(0xFFE2E8F0),
              color: pct >= 80 ? const Color(0xFF059669) : _brandBlue,
            ),
          ),
        ],
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════
  // التبويب 1: بيانات المشروع والقطاع
  // ════════════════════════════════════════════════════════════════
  Widget _buildSetupTab(EngineeringProjectModel project, bool isRtl) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: _CardShell(
        icon: Icons.domain_rounded,
        title: _tr('بيانات المشروع والقطاع', 'Project Setup & Sector', 'پروجیکٹ سیٹ اپ اور شعبہ', 'परियोजना सेटअप और क्षेत्र'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<ProjectSector>(
              value: project.sector,
              decoration: _inputDecoration(_tr('قطاع المشروع', 'Project Sector', 'پروجیکٹ کا شعبہ', 'परियोजना क्षेत्र')),
              style: const TextStyle(fontSize: 13, color: Color(0xFF1E293B), fontFamily: 'Tajawal'),
              items: ProjectSector.values
                  .map(
                    (s) => DropdownMenuItem(
                      value: s,
                      child: Text(s.label(isRtl)),
                    ),
                  )
                  .toList(),
              onChanged: (newSector) {
                if (newSector == null) return;
                _updateActiveProject(
                  project.copyWith(
                    sector: newSector,
                    checklists: EngineeringProjectModel.defaultChecklistsForSector(newSector),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nameCtrl,
              decoration: _inputDecoration(_tr('اسم المشروع', 'Project Name', 'پروجیکٹ کا نام', 'परियोजना का नाम')),
              onChanged: (v) => _updateActiveProject(project.copyWith(name: v)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _locationCtrl,
              decoration: _inputDecoration(_tr('الموقع / المدينة', 'Location / City', 'مقام / شہر', 'स्थान / शहर')),
              onChanged: (v) => _updateActiveProject(project.copyWith(location: v)),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _engineerCtrl,
                    decoration: _inputDecoration(_tr('المهندس المسؤول', 'Lead Engineer', 'ذمہ دار انجینئر', 'मुख्य इंजीनियर')),
                    onChanged: (v) => _updateActiveProject(project.copyWith(leadEngineer: v)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _versionCtrl,
                    decoration: _inputDecoration(_tr('الإصدار', 'Version', 'ورژن', 'संस्करण')),
                    onChanged: (v) => _updateActiveProject(project.copyWith(version: v)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              isRtl
                  ? '✓ يتم حفظ التعديلات تلقائياً على جهازك للعمل بدون إنترنت (Auto-Save).'
                  : '✓ Changes auto-save locally for offline use.',
              style: const TextStyle(fontSize: 11, color: Color(0xFF059669), fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════
  // التبويب 2: الدراسة وجدول الكميات الذكي
  // ════════════════════════════════════════════════════════════════
  Widget _buildStudyAndBoqTab(EngineeringProjectModel project, bool isRtl) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardShell(
            icon: Icons.auto_awesome_rounded,
            title: _tr('الدراسة الهندسية الذكية (Scope & WBS)', 'AI Study (Scope & WBS)', 'AI انجینئرنگ اسٹڈی (Scope & WBS)', 'AI इंजीनियरिंग अध्ययन (Scope & WBS)'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _tr(
                      'تنبيه: مخرجات الذكاء الاصطناعي تقديرية واسترشادية فقط وتخضع لمراجعة المهندس المختص.',
                      'Notice: AI outputs are advisory estimates only and require qualified engineer review.',
                      'انتباہ: AI کے نتائج صرف تخمینی اور رہنمائی کے لیے ہیں اور مستند انجینئر کے جائزے کے تابع ہیں۔',
                      'सूचना: AI आउटपुट केवल सलाहकार अनुमान हैं और योग्य इंजीनियर की समीक्षा के अधीन हैं।',
                    ),
                    style: const TextStyle(fontSize: 11, color: Color(0xFF92400E), fontWeight: FontWeight.w600),
                  ),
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
                    onPressed: _isGeneratingAi ? null : () => _generateAiProjectStudy(isRtl),
                    icon: _isGeneratingAi
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.auto_awesome_rounded, size: 18),
                    label: Text(
                      _tr(
                        'توليد الدراسة الهندسية بالذكاء الاصطناعي',
                        'Generate AI Engineering Study',
                        'AI انجینئرنگ اسٹڈی تیار کریں',
                        'AI इंजीनियरिंग अध्ययन जनरेट करें',
                      ),
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _studyCtrl,
                  maxLines: 6,
                  decoration: _inputDecoration(
                    _tr(
                      'نص الدراسة الهندسية (قابل للتعديل)',
                      'Engineering Study (Editable)',
                      'انجینئرنگ اسٹڈی کا متن (قابلِ تدوین)',
                      'इंजीनियरिंग अध्ययन पाठ (संपादन योग्य)',
                    ),
                  ),
                  onChanged: (v) => _updateActiveProject(project.copyWith(aiStudyText: v)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _CardShell(
            icon: Icons.list_alt_rounded,
            title: _tr(
              'جدول الكميات التفاعلي (BOQ)',
              'Editable Bill of Quantities (BOQ)',
              'قابلِ تدوین بل آف کوانٹیٹیز (BOQ)',
              'संपादन योग्य मात्रा विवरण (BOQ)',
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (project.boqItems.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                      _tr(
                        'لا توجد بنود كميات بعد. أضف أول بند.',
                        'No BOQ items yet. Add your first item.',
                        'ابھی تک کوئی BOQ آئٹم نہیں۔ پہلا آئٹم شامل کریں۔',
                        'अभी तक कोई BOQ आइटम नहीं है। पहला आइटम जोड़ें।',
                      ),
                      style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  )
                else
                  ...project.boqItems.map((item) => Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.name,
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${item.quantity} ${item.unit}${item.specification.isNotEmpty ? " • ${item.specification}" : ""}',
                                    style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                  ),
                                  if (item.notes.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      item.notes,
                                      style: const TextStyle(fontSize: 10.5, color: Color(0xFF475569)),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 18, color: _brandBlue),
                              onPressed: () => _showBoqItemDialog(project, isRtl, existing: item),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Colors.redAccent),
                              onPressed: () {
                                final updated = project.boqItems.where((b) => b.id != item.id).toList();
                                _updateActiveProject(project.copyWith(boqItems: updated));
                              },
                            ),
                          ],
                        ),
                      )),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _brandBlue,
                          side: const BorderSide(color: _brandBlue),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () => _showBoqItemDialog(project, isRtl),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: Text(_tr('إضافة بند BOQ', 'Add BOQ Item', 'BOQ آئٹم شامل کریں', 'BOQ आइटम जोड़ें'),
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF059669),
                          side: const BorderSide(color: Color(0xFF059669)),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () {
                          final queryAr = project.boqItems.isNotEmpty
                              ? project.boqItems.map((e) => e.name).take(3).join('، ')
                              : 'مواد ومعدات مشروع ${project.sector.label(true)}';
                          final queryEn = project.boqItems.isNotEmpty
                              ? project.boqItems.map((e) => e.name).take(3).join(', ')
                              : '${project.sector.label(false)} project materials & equipment';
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
                        label: Text(_tr('بحث عن المواد', 'Find Materials', 'مواد تلاش کریں', 'सामग्री खोजें'),
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showBoqItemDialog(
    EngineeringProjectModel project,
    bool isRtl, {
    BoqItem? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final qtyCtrl = TextEditingController(text: existing?.quantity.toString() ?? '1');
    final unitCtrl = TextEditingController(text: existing?.unit ?? _tr('قطعة', 'pcs', 'عدد', 'नग'));
    final specCtrl = TextEditingController(text: existing?.specification ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          existing == null
              ? _tr('إضافة بند BOQ', 'Add BOQ Item', 'BOQ آئٹم شامل کریں', 'BOQ आइटम जोड़ें')
              : _tr('تعديل بند BOQ', 'Edit BOQ Item', 'BOQ آئٹم میں ترمیم کریں', 'BOQ आइटम संपादित करें'),
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: _inputDecoration(_tr('اسم المادة / البند', 'Material / Item Name', 'مواد / آئٹم کا نام', 'सामग्री / आइटम का नाम'))),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: qtyCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: _inputDecoration(_tr('الكمية', 'Qty', 'مقدار', 'मात्रा')),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(controller: unitCtrl, decoration: _inputDecoration(_tr('الوحدة', 'Unit', 'یونٹ', 'इकाई'))),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(controller: specCtrl, decoration: _inputDecoration(_tr('الوصف / المواصفات', 'Description / Spec', 'تفصیل / خصوصیات', 'विवरण / विनिर्देश'))),
              const SizedBox(height: 8),
              TextField(
                controller: notesCtrl,
                maxLines: 2,
                decoration: _inputDecoration(_tr('ملاحظات', 'Notes', 'نوٹس', 'नोट्स')),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(_tr('إلغاء', 'Cancel', 'منسوخ کریں', 'रद्द करें'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _brandBlue, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(_tr('حفظ', 'Save', 'محفوظ کریں', 'सहेजें')),
          ),
        ],
      ),
    );

    if (saved == true && nameCtrl.text.trim().isNotEmpty) {
      final item = BoqItem(
        id: existing?.id ?? 'BOQ_${DateTime.now().millisecondsSinceEpoch}',
        name: nameCtrl.text.trim(),
        quantity: double.tryParse(qtyCtrl.text.trim()) ?? 1.0,
        unit: unitCtrl.text.trim().isEmpty ? 'pcs' : unitCtrl.text.trim(),
        specification: specCtrl.text.trim(),
        notes: notesCtrl.text.trim(),
      );
      final list = List<BoqItem>.from(project.boqItems);
      final idx = list.indexWhere((b) => b.id == item.id);
      if (idx >= 0) {
        list[idx] = item;
      } else {
        list.add(item);
      }
      await _updateActiveProject(project.copyWith(boqItems: list));
    }
  }

  // ════════════════════════════════════════════════════════════════
  // التبويب 3: الميزانية والمدة التقديرية
  // ════════════════════════════════════════════════════════════════
  Widget _buildBudgetAndTimelineTab(EngineeringProjectModel project, bool isRtl) {
    final int varianceDays = project.actualDays - project.estimatedDays;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardShell(
            icon: Icons.payments_rounded,
            title: _tr('حاسبة الميزانية (Offline)', 'Offline Budget Calculator', 'آف لائن بجٹ کیلکولیٹر', 'ऑफ़लाइन बजट कैलकुलेटर'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  value: project.currency,
                  decoration: _inputDecoration(_tr('العملة', 'Currency', 'کرنسی', 'मुद्रा')),
                  items: const ['SAR', 'USD', 'JOD', 'AED', 'EGP', 'EUR']
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (c) {
                    if (c != null) _updateActiveProject(project.copyWith(currency: c));
                  },
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _materialsCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: _inputDecoration(_tr('المواد', 'Materials', 'مواد', 'सामग्री')),
                        onChanged: (v) => _updateActiveProject(
                          project.copyWith(materialsCost: double.tryParse(v) ?? 0),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _laborCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: _inputDecoration(_tr('العمالة', 'Labor', 'مزدوری', 'श्रम')),
                        onChanged: (v) => _updateActiveProject(
                          project.copyWith(laborCost: double.tryParse(v) ?? 0),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _equipmentCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: _inputDecoration(_tr('المعدات والنقل', 'Equipment', 'آلات اور نقل و حمل', 'उपकरण')),
                        onChanged: (v) => _updateActiveProject(
                          project.copyWith(equipmentCost: double.tryParse(v) ?? 0),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _contingencyCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: _inputDecoration(_tr('الطوارئ (%)', 'Contingency (%)', 'ہنگامی (%)', 'आकस्मिकता (%)')),
                        onChanged: (v) => _updateActiveProject(
                          project.copyWith(contingencyPercent: double.tryParse(v) ?? 0),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    children: [
                      _summaryRow(
                        _tr('المجموع الفرعي', 'Subtotal', 'ذیلی مجموعہ', 'उप-योग'),
                        '${project.subtotalCost.toStringAsFixed(2)} ${project.currency}',
                      ),
                      _summaryRow(
                        _tr('احتياطي الطوارئ', 'Contingency', 'ہنگامی ریزرو', 'आकस्मिकता रिजर्व'),
                        '${project.contingencyAmount.toStringAsFixed(2)} ${project.currency}',
                      ),
                      _summaryRow(
                        _tr('الإجمالي التقديري', 'Total Budget', 'کل تخمینہ بجٹ', 'कुल अनुमानित बजट'),
                        '${project.totalBudget.toStringAsFixed(2)} ${project.currency}',
                        highlight: true,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _CardShell(
            icon: Icons.schedule_rounded,
            title: _tr('المدة الزمنية وساعات العمل', 'Timeline & Man-Hours', 'ٹائم لائن اور کام کے گھنٹے', 'समयरेखा और मानव-घंटे'),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _manHoursCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: _inputDecoration(
                          _tr('إجمالي ساعات العمل (Man-Hours)', 'Total Man-Hours', 'کل کام کے گھنٹے', 'कुल मानव-घंटे'),
                        ),
                        onChanged: (v) {
                          final mh = double.tryParse(v) ?? 0;
                          final denom = project.teamSize * project.dailyHours;
                          final calcDays = (mh > 0 && denom > 0) ? (mh / denom).ceil() : project.estimatedDays;
                          _estDaysCtrl.text = calcDays.toString();
                          _updateActiveProject(
                            project.copyWith(totalManHours: mh, estimatedDays: calcDays),
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _teamSizeCtrl,
                        keyboardType: TextInputType.number,
                        decoration: _inputDecoration(
                          _tr('عدد العمال/الفنيين', 'Team Size', 'ٹیم کا سائز', 'टीम का आकार'),
                        ),
                        onChanged: (v) {
                          final ts = (int.tryParse(v) ?? 1).clamp(1, 500);
                          final denom = ts * project.dailyHours;
                          final calcDays = (project.totalManHours > 0 && denom > 0)
                              ? (project.totalManHours / denom).ceil()
                              : project.estimatedDays;
                          _estDaysCtrl.text = calcDays.toString();
                          _updateActiveProject(
                            project.copyWith(teamSize: ts, estimatedDays: calcDays),
                          );
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _dailyHoursCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: _inputDecoration(_tr('ساعات/يوم', 'Hours/Day', 'گھنٹے/دن', 'घंटे/दिन')),
                        onChanged: (v) {
                          final dh = (double.tryParse(v) ?? 8).clamp(0.5, 24.0);
                          final denom = project.teamSize * dh;
                          final calcDays = (project.totalManHours > 0 && denom > 0)
                              ? (project.totalManHours / denom).ceil()
                              : project.estimatedDays;
                          _estDaysCtrl.text = calcDays.toString();
                          _updateActiveProject(
                            project.copyWith(dailyHours: dh, estimatedDays: calcDays),
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _weeklyDaysCtrl,
                        keyboardType: TextInputType.number,
                        decoration: _inputDecoration(_tr('أيام/أسبوع', 'Days/Week', 'دن/ہفتہ', 'दिन/सप्ताह')),
                        onChanged: (v) => _updateActiveProject(
                          project.copyWith(weeklyDays: int.tryParse(v) ?? 6),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _estDaysCtrl,
                        keyboardType: TextInputType.number,
                        decoration: _inputDecoration(_tr('المدة التقديرية (أيام)', 'Est. Days', 'تخمینی دن', 'अनुमानित दिन')),
                        onChanged: (v) => _updateActiveProject(
                          project.copyWith(estimatedDays: int.tryParse(v) ?? 0),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _actDaysCtrl,
                        keyboardType: TextInputType.number,
                        decoration: _inputDecoration(_tr('المدة الفعلية (أيام)', 'Actual Days', 'حقیقی دن', 'वास्तविक दिन')),
                        onChanged: (v) => _updateActiveProject(
                          project.copyWith(actualDays: int.tryParse(v) ?? 0),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  _tr(
                    'المعادلة: ${project.totalManHours.toStringAsFixed(0)} ÷ (${project.teamSize} × ${project.dailyHours.toStringAsFixed(1)}) = ${project.estimatedDays} يوم عمل تقديري',
                    'Formula: ${project.totalManHours.toStringAsFixed(0)} ÷ (${project.teamSize} × ${project.dailyHours.toStringAsFixed(1)}) = ${project.estimatedDays} est. days',
                    'فارمولا: ${project.totalManHours.toStringAsFixed(0)} ÷ (${project.teamSize} × ${project.dailyHours.toStringAsFixed(1)}) = ${project.estimatedDays} تخمینی دن',
                    'सूत्र: ${project.totalManHours.toStringAsFixed(0)} ÷ (${project.teamSize} × ${project.dailyHours.toStringAsFixed(1)}) = ${project.estimatedDays} अनुमानित दिन',
                  ),
                  style: const TextStyle(fontSize: 11, color: _brandBlue, fontWeight: FontWeight.w600),
                ),
                if (project.actualDays > 0) ...[
                  const SizedBox(height: 6),
                  Text(
                    varianceDays > 0
                        ? _tr('تجاوز عن المقدر بـ $varianceDays يوم', 'Over estimate by $varianceDays days', 'تخمینے سے $varianceDays دن زیادہ', 'अनुमान से $varianceDays दिन अधिक')
                        : _tr('ضمن الخطة الزمنية (${varianceDays.abs()} يوم وفر)', 'On/Ahead of schedule (${varianceDays.abs()}d)', 'شیڈول کے مطابق (${varianceDays.abs()} دن بچت)', 'समय पर/समय से आगे (${varianceDays.abs()} दिन)'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: varianceDays > 0 ? Colors.red.shade700 : const Color(0xFF059669),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════
  // التبويب 4: التنفيذ والفحص والتسليم
  // ════════════════════════════════════════════════════════════════
  Widget _buildExecutionAndHandoverTab(EngineeringProjectModel project, bool isRtl) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardShell(
            icon: Icons.fact_check_rounded,
            title: _tr('قوائم الفحص والتحقق (3 مراحل)', 'Inspection Checklists (3 Stages)', 'معائنہ چیک لسٹ (3 مراحل)', 'निरीक्षण चेकलिस्ट (3 चरण)'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: ChecklistStage.values.map((stage) {
                final items = project.checklists.where((c) => c.stage == stage).toList();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        stage.label(isRtl),
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: _brandBlue),
                      ),
                    ),
                    ...items.map((item) => _buildChecklistItemCard(project, item, isRtl)),
                  ],
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 14),
          _CardShell(
            icon: Icons.report_problem_rounded,
            title: _tr('سجل الملاحظات الفنية (Punch List / NCR)', 'Punch List / NCR Log', 'پنچ لسٹ / NCR لاگ', 'पंच लिस्ट / NCR लॉग'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (project.punchList.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      _tr('لا توجد ملاحظات مسجلة حالياً.', 'No punch items logged yet.', 'ابھی تک کوئی پنچ آئٹم درج نہیں۔', 'अभी तक कोई पंच आइटम दर्ज नहीं है।'),
                      style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  )
                else
                  ...project.punchList.map((p) {
                    Uint8List? previewBytes;
                    if (p.imageBase64 != null && p.imageBase64!.isNotEmpty) {
                      try {
                        previewBytes = base64Decode(p.imageBase64!);
                      } catch (_) {}
                    }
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
                                  p.description,
                                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${p.status.label(isRtl)} • ${p.priority.label(isRtl)}${p.assignee.isNotEmpty ? " • ${p.assignee}" : ""}',
                                  style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                ),
                              ],
                            ),
                          ),
                          if (previewBytes != null) ...[
                            const SizedBox(width: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: Image.memory(previewBytes, width: 48, height: 48, fit: BoxFit.cover),
                            ),
                          ],
                          PopupMenuButton<PunchStatus>(
                            icon: const Icon(Icons.more_vert_rounded, size: 18),
                            onSelected: (newStatus) {
                              final updated = project.punchList
                                  .map((item) => item.id == p.id ? item.copyWith(status: newStatus) : item)
                                  .toList();
                              _updateActiveProject(project.copyWith(punchList: updated));
                            },
                            itemBuilder: (_) => PunchStatus.values
                                .map((s) => PopupMenuItem(value: s, child: Text(s.label(isRtl))))
                                .toList(),
                          ),
                        ],
                      ),
                    );
                  }),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _brandBlue,
                    side: const BorderSide(color: _brandBlue),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () => _showAddPunchDialog(project, isRtl),
                  icon: const Icon(Icons.add_a_photo_rounded, size: 18),
                  label: Text(_tr('إضافة ملاحظة فنية + صورة', 'Add Punch Item + Photo', 'پنچ آئٹم + تصویر شامل کریں', 'पंच आइटम + फ़ोटो जोड़ें'),
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                ),
              ],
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
                onPressed: _isExportingPdf ? null : () => _exportProjectPdf(btnCtx, isRtl),
                icon: _isExportingPdf
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.picture_as_pdf_rounded, size: 20),
                label: Text(
                  _tr('تصدير التقرير الهندسي للمشروع PDF', 'Export Engineering Project PDF', 'انجینئرنگ پروجیکٹ PDF ایکسپورٹ کریں', 'इंजीनियरिंग परियोजना PDF निर्यात करें'),
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChecklistItemCard(
    EngineeringProjectModel project,
    ProjectChecklistItem item,
    bool isRtl,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  item.title(isRtl),
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1E293B),
                  ),
                ),
              ),
              IconButton(
                tooltip: _tr('ملاحظة المفتش', 'Inspector Note', 'انسپکٹر نوٹ', 'निरीक्षक नोट'),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                icon: Icon(
                  item.inspectorNote.isNotEmpty
                      ? Icons.edit_note_rounded
                      : Icons.note_add_outlined,
                  size: 20,
                  color: _brandBlue,
                ),
                onPressed: () => _showInspectorNoteDialog(project, item, isRtl),
              ),
            ],
          ),
          if (item.inspectorNote.isNotEmpty || item.checkedAt.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              '${item.inspectorNote.isNotEmpty ? "${item.inspectorNote} " : ""}${item.checkedAt.isNotEmpty ? "(${item.checkedAt})" : ""}',
              style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _checklistStatusChip(
                project: project,
                item: item,
                targetStatus: ChecklistStatus.pass,
                label: _tr('مطابق (Pass)', 'Pass', 'پاس (Pass)', 'पास (Pass)'),
                activeColor: const Color(0xFF047857),
                activeBg: const Color(0xFFD1FAE5),
              ),
              _checklistStatusChip(
                project: project,
                item: item,
                targetStatus: ChecklistStatus.fail,
                label: _tr('غير مطابق (Fail)', 'Fail', 'فیل (Fail)', 'फेल (Fail)'),
                activeColor: const Color(0xFFB91C1C),
                activeBg: const Color(0xFFFEE2E2),
              ),
              _checklistStatusChip(
                project: project,
                item: item,
                targetStatus: ChecklistStatus.na,
                label: _tr('غير منطبق (N/A)', 'N/A', 'لاگو نہیں (N/A)', 'लागू नहीं (N/A)'),
                activeColor: const Color(0xFF475569),
                activeBg: const Color(0xFFE2E8F0),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _checklistStatusChip({
    required EngineeringProjectModel project,
    required ProjectChecklistItem item,
    required ChecklistStatus targetStatus,
    required String label,
    required Color activeColor,
    required Color activeBg,
  }) {
    final bool isSelected = item.status == targetStatus;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () {
        final now = DateTime.now();
        final stamp =
            '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} '
            '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
        final nextStatus = isSelected ? ChecklistStatus.pending : targetStatus;
        final updated = project.checklists.map((c) {
          return c.id == item.id
              ? c.copyWith(
                  status: nextStatus,
                  checkedAt: nextStatus == ChecklistStatus.pending ? '' : stamp,
                )
              : c;
        }).toList();
        _updateActiveProject(project.copyWith(checklists: updated));
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? activeBg : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? activeColor : const Color(0xFFCBD5E1),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.bold,
            color: isSelected ? activeColor : const Color(0xFF64748B),
          ),
        ),
      ),
    );
  }

  Future<void> _showInspectorNoteDialog(
    EngineeringProjectModel project,
    ProjectChecklistItem item,
    bool isRtl,
  ) async {
    final noteCtrl = TextEditingController(text: item.inspectorNote);
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          _tr('ملاحظة المفتش الهندسي', 'Inspector Note', 'انجینئرنگ انسپکٹر نوٹ', 'इंजीनियरिंग निरीक्षक नोट'),
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        content: TextField(
          controller: noteCtrl,
          maxLines: 3,
          decoration: _inputDecoration(
            _tr('أدخل ملاحظة الفحص', 'Enter inspection note', 'معائنہ نوٹ درج کریں', 'निरीक्षण नोट दर्ज करें'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(_tr('إلغاء', 'Cancel', 'منسوخ کریں', 'रद्द करें')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _brandBlue,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(_tr('حفظ', 'Save', 'محفوظ کریں', 'सहेजें')),
          ),
        ],
      ),
    );
    if (saved == true) {
      final updated = project.checklists.map((c) {
        return c.id == item.id
            ? c.copyWith(inspectorNote: noteCtrl.text.trim())
            : c;
      }).toList();
      await _updateActiveProject(project.copyWith(checklists: updated));
    }
  }

  Future<void> _showAddPunchDialog(EngineeringProjectModel project, bool isRtl) async {
    final descCtrl = TextEditingController();
    final assigneeCtrl = TextEditingController();
    final dueCtrl = TextEditingController();
    PunchPriority priority = PunchPriority.medium;
    String? imageB64;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            _tr('إضافة ملاحظة فنية (Punch Item)', 'Add Punch Item', 'پنچ آئٹم شامل کریں', 'पंच आइटम जोड़ें'),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: descCtrl,
                  maxLines: 2,
                  decoration: _inputDecoration(_tr('وصف الملاحظة', 'Description', 'تفصیل', 'विवरण')),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: assigneeCtrl,
                  decoration: _inputDecoration(_tr('المسؤول', 'Assignee', 'ذمہ دار', 'जिम्मेदार व्यक्ति')),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<PunchPriority>(
                        value: priority,
                        decoration: _inputDecoration(_tr('الأولوية', 'Priority', 'ترجیح', 'प्राथमिकता')),
                        items: PunchPriority.values
                            .map((p) => DropdownMenuItem(value: p, child: Text(p.label(isRtl))))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setDialogState(() => priority = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: dueCtrl,
                        decoration: _inputDecoration(_tr('الموعد', 'Due Date', 'آخری تاریخ', 'नियत तारीख'), hint: '2026-12-30'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    try {
                      final picked = await _imagePicker.pickImage(
                        source: ImageSource.gallery,
                        maxWidth: 800,
                        maxHeight: 800,
                        imageQuality: 65,
                      );
                      if (picked != null) {
                        final bytes = await picked.readAsBytes();
                        setDialogState(() => imageB64 = base64Encode(bytes));
                      }
                    } catch (_) {}
                  },
                  icon: Icon(
                    imageB64 != null ? Icons.check_circle_rounded : Icons.add_photo_alternate_rounded,
                    color: imageB64 != null ? const Color(0xFF059669) : _brandBlue,
                  ),
                  label: Text(
                    imageB64 != null
                        ? _tr('تم إرفاق الصورة المضغوطة', 'Compressed Image Attached', 'کمپریسڈ تصویر منسلک ہو گئی', 'संपीड़ित छवि संलग्न')
                        : _tr('إرفاق صورة مضغوطة', 'Attach Compressed Photo', 'کمپریسڈ تصویر منسلک کریں', 'संपीड़ित फ़ोटो संलग्न करें'),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(_tr('إلغاء', 'Cancel', 'منسوخ کریں', 'रद्द करें'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _brandBlue, foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(_tr('إضافة', 'Add', 'شامل کریں', 'जोड़ें')),
            ),
          ],
        ),
      ),
    );

    if (saved == true && descCtrl.text.trim().isNotEmpty) {
      final item = PunchListItem(
        id: 'PNC_${DateTime.now().millisecondsSinceEpoch}',
        description: descCtrl.text.trim(),
        assignee: assigneeCtrl.text.trim(),
        priority: priority,
        dueDate: dueCtrl.text.trim(),
        status: PunchStatus.open,
        imageBase64: imageB64,
      );
      final updated = List<PunchListItem>.from(project.punchList)..insert(0, item);
      await _updateActiveProject(project.copyWith(punchList: updated));
    }
  }

  Widget _summaryRow(String label, String value, {bool highlight = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w600)),
          Text(
            value,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
              color: highlight ? _brandBlue : const Color(0xFF1E293B),
            ),
          ),
        ],
      ),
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

class _CardShell extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget child;

  const _CardShell({required this.icon, required this.title, required this.child});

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
              Icon(icon, size: 19, color: _EngineeringProjectsScreenState._brandBlue),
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
