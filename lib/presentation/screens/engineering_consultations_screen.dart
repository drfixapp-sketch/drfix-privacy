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

import 'package:dr_fix/main.dart';
import 'package:dr_fix/presentation/providers/auth_provider.dart';
import 'package:dr_fix/presentation/screens/forum_screen.dart';
import 'package:dr_fix/presentation/screens/home_screen.dart';
import 'package:dr_fix/presentation/widgets/custom_drawer.dart';

class EngineeringConsultationsScreen extends ConsumerStatefulWidget {
  const EngineeringConsultationsScreen({Key? key}) : super(key: key);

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

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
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
              isRtl ? 'تعذر اختيار الصورة' : 'Could not select photo',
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
            isRtl
                ? 'تم إرسال هذا الطلب بالفعل في هذه الجلسة.'
                : 'This request was already submitted in this session.',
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
      if (_canWriteFirestore) {
        await FirebaseFirestore.instance
            .collection('engineering_consultations')
            .doc(refCode)
            .set({
          ...payload,
          'serverTimestamp': FieldValue.serverTimestamp(),
        });
      } else {
        await _saveLocalBackup(_localConsultsKey, payload);
      }

      if (!mounted) return;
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
      await _saveLocalBackup(_localConsultsKey, payload);
      if (!mounted) return;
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
              isRtl
                  ? 'يمكنك المراسلة مباشرة على info@drfix-app.com'
                  : 'Please email us directly at info@drfix-app.com',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isRtl
                  ? 'البريد الرسمي: info@drfix-app.com'
                  : 'Official email: info@drfix-app.com',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isRtl = ref.watch(localeProvider).languageCode == 'ar';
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
                isRtl ? 'الاستشارات الهندسية' : 'Engineering Consultations',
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
                        isRtl
                            ? 'استشارات هندسية مجانية 100%'
                            : '100% Free Engineering Consultations',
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
                  isRtl
                      ? 'يقدمها نخبة من المهندسين والخبراء المتطوعين لخدمة المجتمع الهندسي. تنويه: الردود تمثل رأياً فنياً استرشادياً فقط ولا تغني عن المعاينة المعتمدة.'
                      : 'Provided by volunteer engineers and domain experts. Disclaimer: Advice is advisory only and does not replace certified on-site inspection.',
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
                    isRtl
                        ? 'تم استلام طلبك بنجاح! الرقم المرجعي: $_confirmedRefCode'
                        : 'Request received! Reference: $_confirmedRefCode',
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
                      isRtl
                          ? 'إرسال نسخة عبر البريد إلى info@drfix-app.com'
                          : 'Send Email Copy to info@drfix-app.com',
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
            title: isRtl
                ? 'نموذج طلب استشارة هندسية'
                : 'Free Consultation Request Form',
            child: Form(
              key: _consultFormKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    value: _selectedDiscipline,
                    decoration: _inputDecoration(
                        isRtl ? 'التخصص الهندسي الرئيسي' : 'Main Discipline'),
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
                        isRtl ? 'نوع الاستشارة' : 'Consultation Type'),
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
                        isRtl ? 'عنوان الاستشارة' : 'Consultation Title'),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? (isRtl ? 'مطلوب إدخال العنوان' : 'Title is required')
                        : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _descCtrl,
                    maxLines: 4,
                    decoration: _inputDecoration(
                        isRtl ? 'وصف المشكلة أو السؤال الهندسي' : 'Problem Description'),
                    validator: (v) => (v == null || v.trim().length < 8)
                        ? (isRtl
                            ? 'يرجى كتابة وصف واضح'
                            : 'Please enter a clear description')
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
                              isRtl ? 'البريد الإلكتروني' : 'Email Address'),
                          validator: (v) => (v == null || !v.contains('@'))
                              ? (isRtl ? 'بريد غير صالح' : 'Valid email required')
                              : null,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          controller: _altContactCtrl,
                          decoration: _inputDecoration(isRtl
                              ? 'تواصل اختياري (واتساب/هاتف)'
                              : 'Optional Contact'),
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
                          ? (isRtl
                              ? 'تم إرفاق صورة مضغوطة (اضغط للتغيير)'
                              : 'Compressed Photo Attached (Tap to change)')
                          : (isRtl
                              ? 'إرفاق صورة واحدة مضغوطة (اختياري)'
                              : 'Attach 1 Compressed Photo (Optional)'),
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
                      isRtl
                          ? 'أوافق على نشر ملخص الاستشارة مستقبلاً بدون بيانات شخصية لتعم الفائدة'
                          : 'I agree to publish an anonymized summary later to help others',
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
                        isRtl ? 'إرسال طلب الاستشارة' : 'Submit Consultation Request',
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
              isRtl
                  ? 'الحصول على حل فوري عبر المساعد الذكي أو المنتدى'
                  : 'Get Instant Help via Smart AI or Forum',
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
                isRtl ? 'خيارات الحل الفوري' : 'Instant Solution Options',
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
                label: Text(isRtl
                    ? 'التشخيص الفوري بالذكاء الاصطناعي'
                    : 'Instant AI Diagnostics'),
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
                label: Text(isRtl
                    ? 'اسأل مجتمع المهندسين الآن'
                    : 'Ask the Engineering Forum'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMyPreviousConsultations(String userId, bool isRtl) {
    if (Firebase.apps.isEmpty) return const SizedBox.shrink();

    return _ShellCard(
      icon: Icons.history_rounded,
      title: isRtl ? 'طلباتي السابقة' : 'My Previous Requests',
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
              isRtl
                  ? 'لا توجد طلبات استشارة مسجلة لحسابك حتى الآن.'
                  : 'No consultation requests recorded for your account yet.',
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
                  isRtl
                      ? 'ساهم بخبرتك الهندسية في مساعدة الآخرين'
                      : 'Share Your Engineering Expertise',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  isRtl
                      ? 'انضم إلى شبكة مستشاري Dr. Fix المتطوعين وشارك في الإجابة عن الاستفسارات التخصصية وقت تفرغك.'
                      : 'Join Dr. Fix volunteer consultants network and answer specialized queries at your own flexible schedule.',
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
                    isRtl
                        ? 'تم تسجيل طلب انضمامك بنجاح للمراجعة والاعتماد!'
                        : 'Your volunteer application was submitted for review!',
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
                      subject: isRtl
                          ? 'طلب انضمام مستشار متطوع - ${_volNameCtrl.text.trim()}'
                          : 'Volunteer Consultant Application - ${_volNameCtrl.text.trim()}',
                      body:
                          'Name: ${_volNameCtrl.text.trim()}\nSpecialty: ${_volSpecialtyCtrl.text.trim()}\nExperience: ${_volExpCtrl.text.trim()}\nLanguages: ${_volLangsCtrl.text.trim()}\nAvailability: $_volAvailability\n\nBio:\n${_volBioCtrl.text.trim()}',
                    ),
                    icon: const Icon(Icons.mail_outline_rounded, size: 17),
                    label: Text(
                      isRtl
                          ? 'إرسال إشعار بريدي إلى info@drfix-app.com'
                          : 'Send Notification Email to info@drfix-app.com',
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
            title: isRtl
                ? 'نموذج تسجيل مستشار متطوع'
                : 'Volunteer Consultant Registration',
            child: Form(
              key: _volunteerFormKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _volNameCtrl,
                    decoration:
                        _inputDecoration(isRtl ? '1. الاسم الكامل' : '1. Full Name'),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? (isRtl ? 'الاسم مطلوب' : 'Name required')
                        : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _volSpecialtyCtrl,
                    decoration: _inputDecoration(isRtl
                        ? '2. التخصص الرئيسي والدقيق'
                        : '2. Main & Sub-Specialty'),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? (isRtl ? 'التخصص مطلوب' : 'Specialty required')
                        : null,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _volExpCtrl,
                          keyboardType: TextInputType.number,
                          decoration: _inputDecoration(isRtl
                              ? '3. سنوات الخبرة'
                              : '3. Years of Exp.'),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? (isRtl ? 'مطلوب' : 'Required')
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
                              isRtl ? '4. البريد الإلكتروني' : '4. Email'),
                          validator: (v) => (v == null || !v.contains('@'))
                              ? (isRtl ? 'بريد غير صالح' : 'Valid email')
                              : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _volLangsCtrl,
                    decoration: _inputDecoration(isRtl
                        ? '5. اللغات المتقنة (مثال: العربية، الإنجليزية)'
                        : '5. Languages (e.g. Arabic, English)'),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? (isRtl ? 'مطلوب' : 'Required')
                        : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _volBioCtrl,
                    maxLines: 3,
                    decoration: _inputDecoration(isRtl
                        ? '6. نبذة مختصرة عن خبراتك'
                        : '6. Brief Bio & Experience'),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? (isRtl ? 'مطلوب' : 'Required')
                        : null,
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: _volAvailability,
                    decoration: _inputDecoration(
                        isRtl ? 'مرونة الوقت المتاح' : 'Availability'),
                    items: [
                      DropdownMenuItem(
                        value: 'when_free',
                        child: Text(isRtl ? 'عند التفرغ' : 'When Available'),
                      ),
                      DropdownMenuItem(
                        value: 'weekly',
                        child: Text(isRtl ? 'أسبوعياً' : 'Weekly'),
                      ),
                      DropdownMenuItem(
                        value: 'monthly',
                        child: Text(isRtl ? 'شهرياً' : 'Monthly'),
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
                        isRtl ? 'تقديم طلب التطوع' : 'Submit Volunteer Application',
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
                      isRtl
                          ? 'الخبرة: $exp سنوات • اللغات: $langs'
                          : 'Experience: $exp yrs • Languages: $langs',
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
