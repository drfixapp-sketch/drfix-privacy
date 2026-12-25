import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:dr_fix/core/localization/app_translations.dart';
import 'package:dr_fix/data/services/pdf_export_service.dart';
import 'package:dr_fix/main.dart';
import 'package:dr_fix/presentation/providers/auth_provider.dart';
import 'package:dr_fix/presentation/screens/forum_screen.dart';
import 'package:dr_fix/presentation/screens/home_screen.dart';
import 'package:dr_fix/presentation/widgets/custom_drawer.dart';

class EngineeringConsultationsScreen extends ConsumerStatefulWidget {
  final int initialTabIndex;
  const EngineeringConsultationsScreen({Key? key, this.initialTabIndex = 0}) : super(key: key);

  static String _resolveScope(String? uid) {
    if (uid != null && uid.trim().isNotEmpty) {
      if (uid.startsWith('GUEST_') || uid == 'GUEST_USER') return 'guest';
      return uid.trim();
    }
    if (Firebase.apps.isNotEmpty) {
      final current = fb_auth.FirebaseAuth.instance.currentUser?.uid;
      if (current != null && current.trim().isNotEmpty) return current.trim();
    }
    return 'guest';
  }

  static String scopedConsultsKey(String? uid) =>
      'dr_fix_local_consultations_v1_${_resolveScope(uid)}';

  static Future<void> _migrateLegacyConsults(SharedPreferences prefs, String? uid) async {
    final sKey = scopedConsultsKey(uid);
    const legacyKey = 'dr_fix_local_consultations_v1';
    if (!prefs.containsKey(sKey) && prefs.containsKey(legacyKey)) {
      final legacy = prefs.getString(legacyKey);
      if (legacy != null && legacy.trim().isNotEmpty) {
        await prefs.setString(sKey, legacy);
      }
      await prefs.remove(legacyKey);
    }
  }

  static Future<List<Map<String, dynamic>>> loadAllConsultations({String? uid}) async {
    final List<Map<String, dynamic>> merged = [];
    final Set<String> seenRefCodes = {};

    // 1. جلب الاستشارات السحابية للمستخدم المسجل
    final scope = _resolveScope(uid);
    if (Firebase.apps.isNotEmpty &&
        scope != 'guest' &&
        fb_auth.FirebaseAuth.instance.currentUser != null) {
      try {
        final snap = await FirebaseFirestore.instance
            .collection('engineering_consultations')
            .where('userId', isEqualTo: scope)
            .get()
            .timeout(const Duration(seconds: 5));
        for (final doc in snap.docs) {
          final data = Map<String, dynamic>.from(doc.data());
          final refCode = (data['refCode'] ?? doc.id).toString();
          data['refCode'] = refCode;
          data['source'] = 'cloud';
          if (seenRefCodes.add(refCode)) {
            merged.add(data);
          }
        }
      } catch (_) {}
    }

    // 2. جلب النسخة المحلية المعزولة
    try {
      final prefs = await SharedPreferences.getInstance();
      await _migrateLegacyConsults(prefs, uid);
      final raw = prefs.getString(scopedConsultsKey(uid));
      if (raw != null && raw.trim().isNotEmpty) {
        final decoded = jsonDecode(raw) as List<dynamic>;
        for (final item in decoded) {
          final map = Map<String, dynamic>.from(item as Map);
          final refCode = (map['refCode'] ?? '').toString();
          map['source'] = map['source'] ?? 'local';
          if (refCode.isEmpty || seenRefCodes.add(refCode)) {
            merged.add(map);
          }
        }
      }
    } catch (_) {}

    merged.sort((a, b) {
      final aDate = DateTime.tryParse(a['createdAt']?.toString() ?? '') ?? DateTime(2000);
      final bDate = DateTime.tryParse(b['createdAt']?.toString() ?? '') ?? DateTime(2000);
      return bDate.compareTo(aDate);
    });

    return merged;
  }

  static Future<void> clearLocalConsultations({String? uid}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(scopedConsultsKey(uid));
    } catch (_) {}
  }

  @override
  ConsumerState<EngineeringConsultationsScreen> createState() =>
      _EngineeringConsultationsScreenState();
}

class _EngineeringConsultationsScreenState
    extends ConsumerState<EngineeringConsultationsScreen>
    with SingleTickerProviderStateMixin {
  static const Color _brandBlue = Color(0xFF0F75BC);
  static const Color _brandBlueLight = Color(0xFF1988D8);
  static const String _localConsultsKey = 'dr_fix_local_consultations_v1';
  static const String _localVolunteersKey = 'dr_fix_local_volunteers_v1';

  late final TabController _tabController;
  final ImagePicker _picker = ImagePicker();

  // ── Tab 1: Ask for Free Consultation ───────────────────────────
  final _consultFormKey = GlobalKey<FormState>();
  String _selectedDiscipline = 'electrical';
  String _selectedConsultType = 'fault_diagnosis';
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _altContactCtrl = TextEditingController();
  String? _attachedImageB64;
  bool _allowPublishSummary = true;
  bool _isSubmittingConsult = false;
  String? _lastSubmittedTitle;
  String? _confirmedRefCode;
  String? _confirmedTitle;
  String? _confirmedDesc;

  // ── Tab 2: Volunteer Consultant ────────────────────────────────
  final _volunteerFormKey = GlobalKey<FormState>();
  final _volNameCtrl = TextEditingController();
  final _volSpecialtyCtrl = TextEditingController();
  final _volExpCtrl = TextEditingController();
  final _volEmailCtrl = TextEditingController();
  final _volLangsCtrl = TextEditingController();
  final _volBioCtrl = TextEditingController();
  String _volAvailability = 'when_free';
  bool _isSubmittingVolunteer = false;
  bool _volunteerSubmitted = false;

  // ── Tab 3: Past Consultations ──────────────────────────────────
  List<Map<String, dynamic>> _myConsultations = [];
  bool _isLoadingConsultations = false;
  bool _isExportingPdf = false;

  @override
  void initState() {
    super.initState();
    final safeIdx = widget.initialTabIndex.clamp(0, 2);
    _tabController = TabController(length: 3, vsync: this, initialIndex: safeIdx);
    _loadMyConsultations();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final user = ref.read(authProvider).user;
      if (user != null && !user.isGuest) {
        if ((user.email ?? '').isNotEmpty) {
          _emailCtrl.text = user.email!;
          _volEmailCtrl.text = user.email!;
        }
        if ((user.displayName ?? '').isNotEmpty) {
          _volNameCtrl.text = user.displayName!;
        }
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _emailCtrl.dispose();
    _altContactCtrl.dispose();
    _volNameCtrl.dispose();
    _volSpecialtyCtrl.dispose();
    _volExpCtrl.dispose();
    _volEmailCtrl.dispose();
    _volLangsCtrl.dispose();
    _volBioCtrl.dispose();
    super.dispose();
  }

  bool get _canWriteFirestore {
    if (Firebase.apps.isEmpty) return false;
    return fb_auth.FirebaseAuth.instance.currentUser != null;
  }

  String _generateRefCode() {
    final code = 1000 + Random().nextInt(9000);
    return 'DRF-$code';
  }

  Future<void> _pickCompressedPhoto(bool isRtl) async {
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 65,
      );
      if (picked != null) {
        final bytes = await picked.readAsBytes();
        if (mounted) {
          setState(() => _attachedImageB64 = base64Encode(bytes));
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _tr('تعذر اختيار الصورة', 'Could not select photo', 'تصویر منتخب نہیں ہو سکی', 'फ़ोटो नहीं चुना जा सका'),
            ),
          ),
        );
      }
    }
  }

  Future<void> _submitConsultation(bool isRtl) async {
    if (_isSubmittingConsult) return;
    if (!(_consultFormKey.currentState?.validate() ?? false)) return;

    final title = _titleCtrl.text.trim();
    if (_lastSubmittedTitle != null &&
        _lastSubmittedTitle!.toLowerCase() == title.toLowerCase()) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFFD97706),
          content: Text(
            _tr(
              'تم إرسال هذا الطلب بالفعل في هذه الجلسة.',
              'This request was already submitted in this session.',
              'یہ درخواست اس سیشن میں پہلے ہی جمع کی جا چکی ہے۔',
              'यह अनुरोध इस सत्र में पहले ही सबमिट किया जा चुका है।',
            ),
          ),
        ),
      );
      return;
    }

    setState(() => _isSubmittingConsult = true);

    final refCode = _generateRefCode();
    final user = ref.read(authProvider).user;
    final payload = <String, dynamic>{
      'refCode': refCode,
      'discipline': _selectedDiscipline,
      'consultationType': _selectedConsultType,
      'title': title,
      'description': _descCtrl.text.trim(),
      'email': _emailCtrl.text.trim(),
      'altContact': _altContactCtrl.text.trim(),
      'imageBase64': _attachedImageB64,
      'allowPublishSummary': _allowPublishSummary,
      'status': 'pending',
      'userId': (user != null && !user.isGuest) ? user.uid : 'guest',
      'isGuest': user == null || user.isGuest,
      'createdAt': DateTime.now().toIso8601String(),
    };

    try {
      final uid = user != null && !user.isGuest ? user.uid : null;
      await _saveLocalBackup(
        EngineeringConsultationsScreen.scopedConsultsKey(uid),
        payload,
      );
      if (_canWriteFirestore) {
        await FirebaseFirestore.instance
            .collection('engineering_consultations')
            .doc(refCode)
            .set({
          ...payload,
          'serverTimestamp': FieldValue.serverTimestamp(),
        });
      }

      if (!mounted) return;
      _loadMyConsultations();
      setState(() {
        _lastSubmittedTitle = title;
        _confirmedRefCode = refCode;
        _confirmedTitle = title;
        _confirmedDesc = _descCtrl.text.trim();
        _titleCtrl.clear();
        _descCtrl.clear();
        _altContactCtrl.clear();
        _attachedImageB64 = null;
      });
    } catch (_) {
      final uid = user != null && !user.isGuest ? user.uid : null;
      await _saveLocalBackup(
        EngineeringConsultationsScreen.scopedConsultsKey(uid),
        payload,
      );
      if (!mounted) return;
      _loadMyConsultations();
      setState(() {
        _lastSubmittedTitle = title;
        _confirmedRefCode = refCode;
        _confirmedTitle = title;
        _confirmedDesc = _descCtrl.text.trim();
      });
    } finally {
      if (mounted) setState(() => _isSubmittingConsult = false);
    }
  }

  Future<void> _submitVolunteer(bool isRtl) async {
    if (_isSubmittingVolunteer) return;
    if (!(_volunteerFormKey.currentState?.validate() ?? false)) return;

    setState(() => _isSubmittingVolunteer = true);
    final user = ref.read(authProvider).user;

    final payload = <String, dynamic>{
      'name': _volNameCtrl.text.trim(),
      'specialty': _volSpecialtyCtrl.text.trim(),
      'experienceYears': _volExpCtrl.text.trim(),
      'email': _volEmailCtrl.text.trim(),
      'languages': _volLangsCtrl.text.trim(),
      'bio': _volBioCtrl.text.trim(),
      'availability': _volAvailability,
      'status': 'pending',
      'userId': (user != null && !user.isGuest) ? user.uid : 'guest',
      'createdAt': DateTime.now().toIso8601String(),
    };

    try {
      if (_canWriteFirestore) {
        await FirebaseFirestore.instance
            .collection('volunteer_consultants')
            .add({
          ...payload,
          'serverTimestamp': FieldValue.serverTimestamp(),
        });
      } else {
        await _saveLocalBackup(_localVolunteersKey, payload);
      }

      if (!mounted) return;
      setState(() => _volunteerSubmitted = true);
    } catch (_) {
      await _saveLocalBackup(_localVolunteersKey, payload);
      if (!mounted) return;
      setState(() => _volunteerSubmitted = true);
    } finally {
      if (mounted) setState(() => _isSubmittingVolunteer = false);
    }
  }

  Future<void> _loadMyConsultations() async {
    if (!mounted) return;
    setState(() => _isLoadingConsultations = true);
    final user = ref.read(authProvider).user;
    final uid = user != null && !user.isGuest ? user.uid : null;
    final items = await EngineeringConsultationsScreen.loadAllConsultations(uid: uid);
    if (!mounted) return;
    setState(() {
      _myConsultations = items;
      _isLoadingConsultations = false;
    });
  }

  Future<void> _exportConsultationPdf(
    BuildContext btnCtx,
    Map<String, dynamic> consult,
    bool isRtl,
  ) async {
    if (_isExportingPdf) return;
    setState(() => _isExportingPdf = true);
    try {
      final box = btnCtx.findRenderObject() as RenderBox?;
      final origin = box != null ? box.localToGlobal(Offset.zero) & box.size : null;
      await PdfExportService.exportAndShareConsultationReport(
        consultation: consult,
        isRtl: isRtl,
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
                'تعذر تصدير ملف PDF: $e',
                'Failed to export PDF: $e',
                'PDF فائل ایکسپورٹ ناکام رہی: $e',
                'PDF फ़ाइल निर्यात विफल रही: $e',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isExportingPdf = false);
    }
  }

  Future<void> _saveLocalBackup(String key, Map<String, dynamic> item) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      final List<dynamic> list = raw != null ? jsonDecode(raw) as List<dynamic> : [];
      list.insert(0, item);
      await prefs.setString(key, jsonEncode(list));
    } catch (_) {}
  }

  Future<void> _launchEmail({
    required bool isRtl,
    required String subject,
    required String body,
  }) async {
    final uri = Uri(
      scheme: 'mailto',
      path: 'info@drfix-app.com',
      queryParameters: {
        'subject': subject,
        'body': body,
      },
    );
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _tr(
                'يمكنك المراسلة مباشرة على info@drfix-app.com',
                'Please email us directly at info@drfix-app.com',
                'آپ براہ راست info@drfix-app.com پر ای میل کر سکتے ہیں',
                'आप सीधे info@drfix-app.com पर ईमेल कर सकते हैं',
              ),
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _tr(
                'البريد الرسمي: info@drfix-app.com',
                'Official email: info@drfix-app.com',
                'سرکاری ای میل: info@drfix-app.com',
                'आधिकारिक ईमेल: info@drfix-app.com',
              ),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final String lang = locale.languageCode;
    final bool isRtl = isRtlLocale(locale);
    final authState = ref.watch(authProvider);
    final bool isRegistered = authState.status == AuthStatus.authenticated &&
        authState.user != null &&
        !authState.user!.isGuest;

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
                  Icons.support_agent_rounded,
                  color: _brandBlue,
                  size: 18,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                AppTr.t(
                  lang,
                  ar: 'الاستشارات الهندسية',
                  en: 'Engineering Consultations',
                  ur: 'انجینئرنگ مشاورت',
                  hi: 'इंजीनियरिंग परामर्श',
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
              Tab(
                text: isRtl
                    ? 'اطلب استشارة مجانية'
                    : 'Ask for Free Consultation',
              ),
              Tab(
                text: isRtl
                    ? 'انضم كمستشار متطوع'
                    : 'Volunteer as Consultant',
              ),
              Tab(
                text: isRtl
                    ? 'استشاراتي السابقة'
                    : 'My Consultations',
              ),
            ],
          ),
        ),
        drawer: const CustomAppDrawer(),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildAskConsultationTab(
                    isRtl: isRtl,
                    isRegistered: isRegistered,
                    userId: authState.user?.uid,
                  ),
                  _buildVolunteerTab(isRtl),
                  _buildMyConsultationsTab(isRtl),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════
  // التبويب الأول: اطلب استشارة هندسية مجانية
  // ════════════════════════════════════════════════════════════════
  Widget _buildAskConsultationTab({
    required bool isRtl,
    required bool isRegistered,
    required String? userId,
  }) {
    final disciplines = isRtl
        ? const {
            'electrical': 'الهندسة الكهربائية والقوى',
            'automation': 'التحكم والأتمتة وPLC',
            'mechanical': 'الهندسة الميكانيكية والموائع',
            'hvac': 'التكييف والتبريد (HVAC)',
            'solar': 'الطاقة والطاقة المتجددة',
            'civil': 'الهندسة المدنية والبنية التحتية',
            'other': 'تخصص هندسي آخر',
          }
        : const {
            'electrical': 'Electrical & Power',
            'automation': 'Automation & PLC',
            'mechanical': 'Mechanical & Fluids',
            'hvac': 'HVAC & Thermal',
            'solar': 'Energy & Solar PV',
            'civil': 'Civil & Infrastructure',
            'other': 'Other Engineering Field',
          };

    final consultTypes = isRtl
        ? const {
            'fault_diagnosis': 'تشخيص عطل ميداني',
            'design_review': 'مراجعة تصميم هندسي',
            'equipment_selection': 'اختيار معدات ومواد',
            'safety': 'سلامة مهنية ومعايير',
            'other': 'استشارة عامة أخرى',
          }
        : const {
            'fault_diagnosis': 'Field Fault Diagnosis',
            'design_review': 'Engineering Design Review',
            'equipment_selection': 'Equipment & Material Selection',
            'safety': 'Safety & Standards',
            'other': 'Other General Inquiry',
          };

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // بطاقة تعريفية مجانية + إخلاء مسؤولية
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [_brandBlue, _brandBlueLight],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.volunteer_activism_rounded,
                        color: Colors.white, size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _tr(
                          'استشارات هندسية مجانية 100%',
                          '100% Free Engineering Consultations',
                          '100% مفت انجینئرنگ مشاورت',
                          '100% मुफ़्त इंजीनियरिंग परामर्श',
                        ),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  _tr(
                    'يقدمها نخبة من المهندسين والخبراء المتطوعين لخدمة المجتمع الهندسي. تنويه: الردود تمثل رأياً فنياً استرشادياً فقط ولا تغني عن المعاينة المعتمدة.',
                    'Provided by volunteer engineers and domain experts. Disclaimer: Advice is advisory only and does not replace certified on-site inspection.',
                    'رضاکار انجینئرز اور ماہرین کی طرف سے فراہم کردہ۔ انتباہ: مشورہ صرف رہنمائی کے لیے ہے اور مستند معائنے کا متبادل نہیں۔',
                    'स्वयंसेवी इंजीनियरों और विशेषज्ञों द्वारा प्रदान किया गया। अस्वीकरण: सलाह केवल मार्गदर्शन के लिए है और प्रमाणित निरीक्षण का विकल्प नहीं है।',
                  ),
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Colors.white.withValues(alpha: 0.94),
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),

          if (_confirmedRefCode != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFD1FAE5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF059669)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _tr(
                      'تم استلام طلبك بنجاح! الرقم المرجعي: $_confirmedRefCode',
                      'Request received! Reference: $_confirmedRefCode',
                      'آپ کی درخواست موصول ہو گئی! حوالہ نمبر: $_confirmedRefCode',
                      'आपका अनुरोध प्राप्त हुआ! संदर्भ संख्या: $_confirmedRefCode',
                    ),
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF047857),
                    ),
                  ),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF047857),
                      side: const BorderSide(color: Color(0xFF059669)),
                    ),
                    onPressed: () => _launchEmail(
                      isRtl: isRtl,
                      subject: '[$_confirmedRefCode] ${_confirmedTitle ?? ""}',
                      body:
                          'Ref: $_confirmedRefCode\nDiscipline: $_selectedDiscipline\nType: $_selectedConsultType\n\n${_confirmedDesc ?? ""}',
                    ),
                    icon: const Icon(Icons.mail_outline_rounded, size: 17),
                    label: Text(
                      _tr(
                        'إرسال نسخة عبر البريد إلى info@drfix-app.com',
                        'Send Email Copy to info@drfix-app.com',
                        'info@drfix-app.com پر ای میل کاپی بھیجیں',
                        'info@drfix-app.com पर ईमेल प्रति भेजें',
                      ),
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 14),
          _ShellCard(
            icon: Icons.edit_note_rounded,
            title: _tr(
              'نموذج طلب استشارة هندسية',
              'Free Consultation Request Form',
              'مفت انجینئرنگ مشاورت کی درخواست کا فارم',
              'मुफ़्त इंजीनियरिंग परामर्श अनुरोध फ़ॉर्म',
            ),
            child: Form(
              key: _consultFormKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    value: _selectedDiscipline,
                    decoration: _inputDecoration(
                        _tr('التخصص الهندسي الرئيسي', 'Main Discipline', 'بنیادی انجینئرنگ شعبہ', 'मुख्य इंजीनियरिंग क्षेत्र')),
                    items: disciplines.entries
                        .map((e) =>
                            DropdownMenuItem(value: e.key, child: Text(e.value)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedDiscipline = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: _selectedConsultType,
                    decoration: _inputDecoration(
                        _tr('نوع الاستشارة', 'Consultation Type', 'مشاورت کی قسم', 'परामर्श प्रकार')),
                    items: consultTypes.entries
                        .map((e) =>
                            DropdownMenuItem(value: e.key, child: Text(e.value)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedConsultType = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _titleCtrl,
                    decoration: _inputDecoration(
                        _tr('عنوان الاستشارة', 'Consultation Title', 'مشاورت کا عنوان', 'परामर्श शीर्षक')),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? _tr('مطلوب إدخال العنوان', 'Title is required', 'عنوان درکار ہے', 'शीर्षक आवश्यक है')
                        : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _descCtrl,
                    maxLines: 4,
                    decoration: _inputDecoration(
                        _tr('وصف المشكلة أو السؤال الهندسي', 'Problem Description', 'مسئلے یا سوال کی تفصیل', 'समस्या का विवरण')),
                    validator: (v) => (v == null || v.trim().length < 8)
                        ? _tr(
                            'يرجى كتابة وصف واضح',
                            'Please enter a clear description',
                            'براہ کرم واضح تفصیل درج کریں',
                            'कृपया स्पष्ट विवरण दर्ज करें',
                          )
                        : null,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration: _inputDecoration(
                              _tr('البريد الإلكتروني', 'Email Address', 'ای میل پتہ', 'ईमेल पता')),
                          validator: (v) => (v == null || !v.contains('@'))
                              ? _tr('بريد غير صالح', 'Valid email required', 'درست ای میل درکار ہے', 'मान्य ईमेल आवश्यक है')
                              : null,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          controller: _altContactCtrl,
                          decoration: _inputDecoration(_tr(
                              'تواصل اختياري (واتساب/هاتف)',
                              'Optional Contact',
                              'اختیاری رابطہ (واٹس ایپ/فون)',
                              'वैकल्पिक संपर्क (व्हाट्सएप/फ़ोन)')),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () => _pickCompressedPhoto(isRtl),
                    icon: Icon(
                      _attachedImageB64 != null
                          ? Icons.check_circle_rounded
                          : Icons.add_a_photo_rounded,
                      color: _attachedImageB64 != null
                          ? const Color(0xFF059669)
                          : _brandBlue,
                      size: 18,
                    ),
                    label: Text(
                      _attachedImageB64 != null
                          ? _tr(
                              'تم إرفاق صورة مضغوطة (اضغط للتغيير)',
                              'Compressed Photo Attached (Tap to change)',
                              'کمپریسڈ تصویر منسلک ہے (تبدیل کرنے کے لیے ٹیپ کریں)',
                              'संपीड़ित फ़ोटो संलग्न (बदलने के लिए टैप करें)',
                            )
                          : _tr(
                              'إرفاق صورة واحدة مضغوطة (اختياري)',
                              'Attach 1 Compressed Photo (Optional)',
                              '1 کمپریسڈ تصویر منسلک کریں (اختیاری)',
                              '1 संपीड़ित फ़ोटो संलग्न करें (वैकल्पिक)',
                            ),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    activeColor: _brandBlue,
                    value: _allowPublishSummary,
                    onChanged: (v) =>
                        setState(() => _allowPublishSummary = v ?? true),
                    title: Text(
                      _tr(
                        'أوافق على نشر ملخص الاستشارة مستقبلاً بدون بيانات شخصية لتعم الفائدة',
                        'I agree to publish an anonymized summary later to help others',
                        'میں دوسروں کی مدد کے لیے ذاتی معلومات کے بغیر خلاصہ شائع کرنے سے اتفاق کرتا ہوں',
                        'मैं दूसरों की मदद के लिए बिना व्यक्तिगत डेटा के सारांश प्रकाशित करने के लिए सहमत हूँ',
                      ),
                      style: const TextStyle(
                          fontSize: 11.5, color: Color(0xFF475569)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _brandBlue,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: _isSubmittingConsult
                          ? null
                          : () => _submitConsultation(isRtl),
                      icon: _isSubmittingConsult
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.send_rounded, size: 18),
                      label: Text(
                        _tr(
                          'إرسال طلب الاستشارة',
                          'Submit Consultation Request',
                          'مشاورت کی درخواست جمع کروائیں',
                          'परामर्श अनुरोध सबमिट करें',
                        ),
                        style: const TextStyle(
                            fontSize: 13.5, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // زر بديل للحصول على حل فوري
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: _brandBlue,
              side: BorderSide(color: _brandBlue.withValues(alpha: 0.45)),
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => _showInstantAlternativesDialog(isRtl),
            icon: const Icon(Icons.flash_on_rounded, size: 18),
            label: Text(
              _tr(
                'الحصول على حل فوري عبر المساعد الذكي أو المنتدى',
                'Get Instant Help via Smart AI or Forum',
                'سمارٹ AI یا فورم کے ذریعے فوری حل حاصل کریں',
                'स्मार्ट AI या फ़ोरम के माध्यम से तुरंत सहायता प्राप्त करें',
              ),
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
            ),
          ),

          if (isRegistered && userId != null) ...[
            const SizedBox(height: 16),
            _buildMyPreviousConsultations(userId, isRtl),
          ],
        ],
      ),
    );
  }

  void _showInstantAlternativesDialog(bool isRtl) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Directionality(
        textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _tr(
                  'خيارات الحل الفوري',
                  'Instant Solution Options',
                  'فوری حل کے اختیارات',
                  'तत्काल समाधान विकल्प',
                ),
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.bold, color: _brandBlue),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _brandBlue,
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const HomeScreen()),
                  );
                },
                icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                label: Text(_tr(
                  'التشخيص الفوري بالذكاء الاصطناعي',
                  'Instant AI Diagnostics',
                  'فوری AI تشخیص',
                  'तत्काल AI निदान',
                )),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ForumScreen()),
                  );
                },
                icon: const Icon(Icons.forum_rounded, size: 18),
                label: Text(_tr(
                  'اسأل مجتمع المهندسين الآن',
                  'Ask the Engineering Forum',
                  'ابھی انجینئرنگ فورم سے پوچھیں',
                  'अभी इंजीनियरिंग फ़ोरम से पूछें',
                )),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String get _lang => ref.read(localeProvider).languageCode;

  String _tr(String ar, String en, String ur, String hi) =>
      AppTr.t(_lang, ar: ar, en: en, ur: ur, hi: hi);

  Widget _buildMyPreviousConsultations(String userId, bool isRtl) {
    if (Firebase.apps.isEmpty) return const SizedBox.shrink();

    return _ShellCard(
      icon: Icons.history_rounded,
      title: _tr('طلباتي السابقة', 'My Previous Requests', 'میری پچھلی درخواستیں', 'मेरे पिछले अनुरोध'),
      child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('engineering_consultations')
            .where('userId', isEqualTo: userId)
            .limit(10)
            .snapshots(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(
                child: Padding(
              padding: EdgeInsets.all(12),
              child: CircularProgressIndicator(strokeWidth: 2),
            ));
          }
          final docs = snap.data?.docs ?? [];
          if (docs.isEmpty) {
            return Text(
              _tr(
                'لا توجد طلبات استشارة مسجلة لحسابك حتى الآن.',
                'No consultation requests recorded for your account yet.',
                'آپ کے اکاؤنٹ کے لیے ابھی تک کوئی مشاورت کی درخواست درج نہیں ہے۔',
                'आपके खाते के लिए अभी तक कोई परामर्श अनुरोध दर्ज नहीं है।',
              ),
              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            );
          }
          return Column(
            children: docs.map((d) {
              final data = d.data();
              final status = data['status']?.toString() ?? 'pending';
              final refCode = data['refCode']?.toString() ?? d.id;
              return Container(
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
                            data['title']?.toString() ?? '-',
                            style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1E293B)),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            refCode,
                            style: const TextStyle(
                                fontSize: 10.5, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: status == 'answered'
                            ? const Color(0xFFD1FAE5)
                            : const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        status,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: status == 'answered'
                              ? const Color(0xFF047857)
                              : const Color(0xFFD97706),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          );
        },
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════
  // التبويب الثاني: انضم كمستشار متطوع
  // ════════════════════════════════════════════════════════════════
  Widget _buildVolunteerTab(bool isRtl) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF047857), Color(0xFF059669)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _tr(
                    'ساهم بخبرتك الهندسية في مساعدة الآخرين',
                    'Share Your Engineering Expertise',
                    'دوسروں کی مدد کے لیے اپنی انجینئرنگ مہارت شیئر کریں',
                    'दूसरों की मदद के लिए अपनी इंजीनियरिंग विशेषज्ञता साझा करें',
                  ),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  _tr(
                    'انضم إلى شبكة مستشاري Dr. Fix المتطوعين وشارك في الإجابة عن الاستفسارات التخصصية وقت تفرغك.',
                    'Join Dr. Fix volunteer consultants network and answer specialized queries at your own flexible schedule.',
                    'Dr. Fix کے رضاکار مشیروں کے نیٹ ورک میں شامل ہوں اور اپنے فارغ وقت میں تخصصی سوالات کے جوابات دیں۔',
                    'Dr. Fix स्वयंसेवी सलाहकार नेटवर्क से जुड़ें और अपने सुविधाजनक समय पर विशेषज्ञ प्रश्नों के उत्तर दें।',
                  ),
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Colors.white.withValues(alpha: 0.94),
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          if (_volunteerSubmitted) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFD1FAE5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF059669)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _tr(
                      'تم تسجيل طلب انضمامك بنجاح للمراجعة والاعتماد!',
                      'Your volunteer application was submitted for review!',
                      'آپ کی رضاکارانہ درخواست جائزے کے لیے جمع کر دی گئی ہے!',
                      'आपका स्वयंसेवक आवेदन समीक्षा के लिए सबमिट हो गया है!',
                    ),
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF047857),
                    ),
                  ),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    onPressed: () => _launchEmail(
                      isRtl: isRtl,
                      subject: _tr(
                        'طلب انضمام مستشار متطوع - ${_volNameCtrl.text.trim()}',
                        'Volunteer Consultant Application - ${_volNameCtrl.text.trim()}',
                        'رضاکار مشیر کی درخواست - ${_volNameCtrl.text.trim()}',
                        'स्वयंसेवी सलाहकार आवेदन - ${_volNameCtrl.text.trim()}',
                      ),
                      body:
                          'Name: ${_volNameCtrl.text.trim()}\nSpecialty: ${_volSpecialtyCtrl.text.trim()}\nExperience: ${_volExpCtrl.text.trim()}\nLanguages: ${_volLangsCtrl.text.trim()}\nAvailability: $_volAvailability\n\nBio:\n${_volBioCtrl.text.trim()}',
                    ),
                    icon: const Icon(Icons.mail_outline_rounded, size: 17),
                    label: Text(
                      _tr(
                        'إرسال إشعار بريدي إلى info@drfix-app.com',
                        'Send Notification Email to info@drfix-app.com',
                        'info@drfix-app.com پر اطلاعی ای میل بھیجیں',
                        'info@drfix-app.com पर सूचना ईमेल भेजें',
                      ),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          _ShellCard(
            icon: Icons.badge_rounded,
            title: _tr(
              'نموذج تسجيل مستشار متطوع',
              'Volunteer Consultant Registration',
              'رضاکار مشیر کی رجسٹریشن',
              'स्वयंसेवी सलाहकार पंजीकरण',
            ),
            child: Form(
              key: _volunteerFormKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _volNameCtrl,
                    decoration: _inputDecoration(
                        _tr('1. الاسم الكامل', '1. Full Name', '1. پورا نام', '1. पूरा नाम')),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? _tr('الاسم مطلوب', 'Name required', 'نام درکار ہے', 'नाम आवश्यक है')
                        : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _volSpecialtyCtrl,
                    decoration: _inputDecoration(_tr(
                        '2. التخصص الرئيسي والدقيق',
                        '2. Main & Sub-Specialty',
                        '2. بنیادی اور ذیلی مہارت',
                        '2. मुख्य और उप-विशेषज्ञता')),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? _tr('التخصص مطلوب', 'Specialty required', 'مہارت درکار ہے', 'विशेषज्ञता आवश्यक है')
                        : null,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _volExpCtrl,
                          keyboardType: TextInputType.number,
                          decoration: _inputDecoration(_tr(
                              '3. سنوات الخبرة',
                              '3. Years of Exp.',
                              '3. تجربے کے سال',
                              '3. अनुभव के वर्ष')),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? _tr('مطلوب', 'Required', 'درکار ہے', 'आवश्यक')
                              : null,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: TextFormField(
                          controller: _volEmailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration: _inputDecoration(
                              _tr('4. البريد الإلكتروني', '4. Email', '4. ای میل', '4. ईमेल')),
                          validator: (v) => (v == null || !v.contains('@'))
                              ? _tr('بريد غير صالح', 'Valid email', 'درست ای میل', 'मान्य ईमेल')
                              : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _volLangsCtrl,
                    decoration: _inputDecoration(_tr(
                        '5. اللغات المتقنة (مثال: العربية، الإنجليزية)',
                        '5. Languages (e.g. Arabic, English)',
                        '5. زبانیں (مثلاً اردو، انگریزی)',
                        '5. भाषाएँ (जैसे हिंदी, अंग्रेज़ी)')),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? _tr('مطلوب', 'Required', 'درکار ہے', 'आवश्यक')
                        : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _volBioCtrl,
                    maxLines: 3,
                    decoration: _inputDecoration(_tr(
                        '6. نبذة مختصرة عن خبراتك',
                        '6. Brief Bio & Experience',
                        '6. مختصر تعارف اور تجربہ',
                        '6. संक्षिप्त परिचय और अनुभव')),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? _tr('مطلوب', 'Required', 'درکار ہے', 'आवश्यक')
                        : null,
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: _volAvailability,
                    decoration: _inputDecoration(
                        _tr('مرونة الوقت المتاح', 'Availability', 'دستیابی', 'उपलब्धता')),
                    items: [
                      DropdownMenuItem(
                        value: 'when_free',
                        child: Text(_tr('عند التفرغ', 'When Available', 'فارغ وقت میں', 'उपलब्ध होने पर')),
                      ),
                      DropdownMenuItem(
                        value: 'weekly',
                        child: Text(_tr('أسبوعياً', 'Weekly', 'ہفتہ وار', 'साप्ताहिक')),
                      ),
                      DropdownMenuItem(
                        value: 'monthly',
                        child: Text(_tr('شهرياً', 'Monthly', 'ماہانہ', 'मासिक')),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _volAvailability = v);
                    },
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _brandBlue,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: _isSubmittingVolunteer
                          ? null
                          : () => _submitVolunteer(isRtl),
                      icon: _isSubmittingVolunteer
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.how_to_reg_rounded, size: 18),
                      label: Text(
                        _tr('تقديم طلب التطوع', 'Submit Volunteer Application', 'رضاکارانہ درخواست جمع کروائیں', 'स्वयंसेवक आवेदन सबमिट करें'),
                        style: const TextStyle(
                            fontSize: 13.5, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          _buildApprovedConsultantsList(isRtl),
        ],
      ),
    );
  }

  /// يعرض قسم فريق المستشارين المعتمدين تلقائياً فقط عندما يكون عددهم >= 3 دون أي بيانات اتصال شخصية.
  Widget _buildApprovedConsultantsList(bool isRtl) {
    if (Firebase.apps.isEmpty) return const SizedBox.shrink();

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('volunteer_consultants')
          .where('status', isEqualTo: 'approved')
          .snapshots(),
      builder: (context, snap) {
        final docs = snap.data?.docs ?? [];
        if (docs.length < 3) {
          return const SizedBox.shrink();
        }
        return _ShellCard(
          icon: Icons.groups_rounded,
          title: isRtl
              ? 'فريق المستشارين المعتمدين (${docs.length})'
              : 'Approved Consultants Team (${docs.length})',
          child: Column(
            children: docs.map((d) {
              final data = d.data();
              final name = data['name']?.toString() ?? '-';
              final spec = data['specialty']?.toString() ?? '-';
              final exp = data['experienceYears']?.toString() ?? '-';
              final langs = data['languages']?.toString() ?? '-';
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
                    Text(
                      name,
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: _brandBlue),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      spec,
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF1E293B)),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _tr(
                        'الخبرة: $exp سنوات • اللغات: $langs',
                        'Experience: $exp yrs • Languages: $langs',
                        'تجربہ: $exp سال • زبانیں: $langs',
                        'अनुभव: $exp वर्ष • भाषाएँ: $langs',
                      ),
                      style: const TextStyle(
                          fontSize: 11, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        );
      },
    );
  }

  Widget _buildMyConsultationsTab(bool isRtl) {
    if (_isLoadingConsultations) {
      return const Center(child: CircularProgressIndicator(color: _brandBlue));
    }
    if (_myConsultations.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.mark_chat_read_outlined, size: 48, color: Colors.blueGrey.shade300),
              const SizedBox(height: 12),
              Text(
                _tr('لا توجد استشارات مسجلة بعد', 'No consultations recorded yet', 'ابھی تک کوئی مشاورت درج نہیں ہوئی', 'अभी तक कोई परामर्श दर्ज नहीं है'),
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
              ),
              const SizedBox(height: 6),
              Text(
                _tr(
                  'أي استشارة ترسلها سيتم حفظها هنا مع رقمها المرجعي لإعادة المتابعة أو التصدير PDF.',
                  'Any consultation you submit will appear here with its reference code for tracking or PDF export.',
                  'آپ جو بھی مشاورت بھیجیں گے وہ ٹریکنگ یا PDF ایکسپورٹ کے لیے اپنے حوالہ کوڈ کے ساتھ یہاں محفوظ ہوگی۔',
                  'आप जो भी परामर्श सबमिट करेंगे वह ट्रैकिंग या PDF निर्यात के लिए संदर्भ कोड के साथ यहाँ दिखाई देगा।',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: _brandBlue,
      onRefresh: _loadMyConsultations,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        itemCount: _myConsultations.length,
        itemBuilder: (ctx, idx) {
          final item = _myConsultations[idx];
          final refCode = (item['refCode'] ?? 'DRF-0000').toString();
          final title = (item['title'] ?? '').toString();
          final desc = (item['description'] ?? '').toString();
          final responseNote = (item['responseNote'] ?? item['reply'] ?? '').toString().trim();
          final status = (item['status'] ?? 'pending').toString();
          final isClosed = status.toLowerCase() == 'answered' || status.toLowerCase() == 'closed';
          final rawDate = (item['createdAt'] ?? '').toString();
          final dateDisplay = rawDate.length >= 16 ? rawDate.substring(0, 16).replaceFirst('T', ' ') : rawDate;
          final lang = ref.read(localeProvider).languageCode;

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: _brandBlue.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        refCode,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: _brandBlue,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: isClosed
                            ? const Color(0xFF059669).withValues(alpha: 0.1)
                            : const Color(0xFFD97706).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        isClosed
                            ? _tr('تم الرد / مغلق', 'Answered', 'جواب دیا گیا / بند', 'उत्तर दिया गया')
                            : _tr('قيد المراجعة', 'Pending', 'زیرِ جائزہ', 'समीक्षाधीन'),
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          color: isClosed ? const Color(0xFF059669) : const Color(0xFFD97706),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E293B),
                  ),
                ),
                if (desc.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    desc,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                  ),
                ],
                if (responseNote.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0FDF4),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFBBF7D0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.engineering_rounded, size: 14, color: Color(0xFF059669)),
                            const SizedBox(width: 6),
                            Text(
                              AppTr.t(
                                lang,
                                ar: 'الرد الهندسي:',
                                en: 'Engineering Response:',
                                ur: 'انجینئرنگ جواب:',
                                hi: 'इंजीनियरिंग उत्तर:',
                              ),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF047857),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          responseNote,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF1E293B),
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      dateDisplay,
                      style: const TextStyle(fontSize: 10.5, color: Color(0xFF94A3B8)),
                    ),
                    Builder(
                      builder: (btnCtx) => TextButton.icon(
                        onPressed: _isExportingPdf
                            ? null
                            : () => _exportConsultationPdf(btnCtx, item, isRtl),
                        icon: const Icon(Icons.picture_as_pdf_rounded, size: 16, color: _brandBlue),
                        label: Text(
                          _tr('تصدير PDF', 'Export PDF', 'PDF ایکسپورٹ', 'PDF निर्यात'),
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: _brandBlue,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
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

class _ShellCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget child;

  const _ShellCard({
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
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon,
                  size: 19,
                  color: _EngineeringConsultationsScreenState._brandBlue),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1E293B)),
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
