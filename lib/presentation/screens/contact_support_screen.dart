import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:dr_fix/core/localization/app_translations.dart';
import 'package:dr_fix/main.dart';
import 'package:dr_fix/data/network/feedback_service.dart';
import 'package:dr_fix/presentation/widgets/custom_drawer.dart';

/// ✉️ شاشة الدعم الفني وإرسال الملاحظات والشكاوى (Contact Support & User Feedback Screen)
/// تدعم اللغات الأربع (ar, en, ur, hi)، والهوية البصرية المعتمدة، وعرض تذاكر المستخدم وردود الإدارة.
class ContactSupportScreen extends ConsumerStatefulWidget {
  final String? initialTitle;
  final String? initialCategory;

  const ContactSupportScreen({
    Key? key,
    this.initialTitle,
    this.initialCategory,
  }) : super(key: key);

  @override
  ConsumerState<ContactSupportScreen> createState() => _ContactSupportScreenState();
}

class _ContactSupportScreenState extends ConsumerState<ContactSupportScreen> {
  static const Color _brandBlue = Color(0xFF0F75BC);
  static const Color _brandBlueLight = Color(0xFF1988D8);

  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _messageController = TextEditingController();
  final _emailController = TextEditingController();

  String _selectedType = 'Bug';
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialTitle != null && widget.initialTitle!.isNotEmpty) {
      _titleController.text = widget.initialTitle!;
    }
    if (widget.initialCategory != null &&
        const ['Bug', 'Suggestion', 'Question'].contains(widget.initialCategory)) {
      _selectedType = widget.initialCategory!;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _messageController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  String get _lang => ref.read(localeProvider).languageCode;

  String _tr(String ar, String en, String ur, String hi) =>
      AppTr.t(_lang, ar: ar, en: en, ur: ur, hi: hi);

  Future<void> _launchEmailSupport() async {
    final String subject = _titleController.text.trim().isNotEmpty
        ? _titleController.text.trim()
        : _tr(
            'ملاحظات مستخدم Dr Fix',
            'Dr Fix User Feedback',
            'Dr Fix صارف کی رائے',
            'Dr Fix उपयोगकर्ता प्रतिक्रिया',
          );

    final String body =
        'Type: $_selectedType\nContact Email: ${_emailController.text.trim()}\n\n${_messageController.text.trim()}';

    final uri = Uri(
      scheme: 'mailto',
      path: 'info@drfix-app.com',
      query:
          'subject=${Uri.encodeComponent("[Dr Fix Support] $subject")}&body=${Uri.encodeComponent(body)}',
    );

    try {
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _tr(
                'البريد الرسمي للدعم: info@drfix-app.com',
                'Official support email: info@drfix-app.com',
                'سرکاری سپورٹ ای میل: info@drfix-app.com',
                'आधिकारिक सहायता ईमेल: info@drfix-app.com',
              ),
            ),
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _tr(
              'البريد الرسمي للدعم: info@drfix-app.com',
              'Official support email: info@drfix-app.com',
              'سرکاری سپورٹ ای میل: info@drfix-app.com',
              'आधिकारिक सहायता ईमेल: info@drfix-app.com',
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final localeState = ref.watch(localeProvider);
    final String lang = localeState.languageCode;
    final bool isRtl = isRtlLocale(localeState);
    final feedbackNotifier = ref.read(feedbackServiceProvider.notifier);
    final feedbacks = ref.watch(feedbackServiceProvider);
    final pendingCount = feedbacks.where((fb) => !fb.isSynced).length;

    final titleLabel = AppTr.t(
      lang,
      ar: 'الدعم الفني وإرسال الملاحظات',
      en: 'Technical Support & Feedback',
      ur: 'تکنیکی مدد اور تاثرات',
      hi: 'तकनीकी सहायता और प्रतिक्रिया',
    );

    final descText = AppTr.t(
      lang,
      ar: 'يسعدنا سماع رأيك! يرجى ملء النموذج أدناه لإرسال استفسارك أو مشكلتك مباشرة للإدارة.',
      en: 'We would love to hear from you! Please fill out the form below to submit your query or issue directly to our team.',
      ur: 'ہمیں آپ کی رائے سن کر خوشی ہوگی! براہ کرم اپنا سوال یا مسئلہ براہ راست انتظامیہ کو بھیجنے کے لیے نیچے دیا گیا فارم پُر کریں۔',
      hi: 'हमें आपकी बात सुनकर खुशी होगी! अपनी समस्या या प्रश्न सीधे हमारी टीम को भेजने के लिए नीचे दिया गया फ़ॉर्म भरें।',
    );

    final feedbackTypes = <String, String>{
      'Bug': AppTr.t(
        lang,
        ar: '🐛 إبلاغ عن مشكلة برمجية (Bug)',
        en: '🐛 Bug Report',
        ur: '🐛 سافٹ ویئر خرابی کی اطلاع (Bug)',
        hi: '🐛 बग / तकनीकी समस्या रिपोर्ट',
      ),
      'Suggestion': AppTr.t(
        lang,
        ar: '💡 اقتراح تحسين للتطبيق (Suggestion)',
        en: '💡 Feature Suggestion',
        ur: '💡 بہتری کی تجویز (Suggestion)',
        hi: '💡 सुधार सुझाव (Suggestion)',
      ),
      'Question': AppTr.t(
        lang,
        ar: '❓ استفسار أو سؤال عام (Question)',
        en: '❓ General Question',
        ur: '❓ عمومی سوال (Question)',
        hi: '❓ सामान्य प्रश्न (Question)',
      ),
    };

    return Directionality(
      textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        drawer: const CustomAppDrawer(),
        appBar: AppBar(
          flexibleSpace: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [_brandBlue, _brandBlueLight],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          iconTheme: const IconThemeData(color: Colors.white),
          elevation: 0,
          centerTitle: true,
          title: Text(
            titleLabel,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16.0),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (pendingCount > 0)
                        Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.orange.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.orange.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.cloud_off_rounded, color: Colors.orange, size: 24),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _tr(
                                        'توجد تذاكر بانتظار المزامنة',
                                        'Pending Offline Tickets',
                                        'آف لائن ٹکٹس مطابقت کے منتظر ہیں',
                                        'ऑफ़लाइन टिकट सिंक की प्रतीक्षा में हैं',
                                      ),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                        color: Colors.orange,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _tr(
                                        'توجد $pendingCount تذاكر مخزنة محلياً بانتظار الاتصال.',
                                        '$pendingCount unsynced tickets waiting for network.',
                                        '$pendingCount غیر مطابقت شدہ ٹکٹس نیٹ ورک کے منتظر ہیں۔',
                                        '$pendingCount अनसिंक किए गए टिकट नेटवर्क की प्रतीक्षा में हैं।',
                                      ),
                                      style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                    ),
                                  ],
                                ),
                              ),
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.orange,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                onPressed: () async {
                                  final count = await feedbackNotifier.syncOfflineFeedbacks();
                                  if (!mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      backgroundColor: count > 0 ? Colors.green : Colors.orange,
                                      content: Text(
                                        count > 0
                                            ? _tr(
                                                'تمت مزامنة وإرسال $count تذكرة بنجاح!',
                                                'Successfully synced $count pending tickets!',
                                                '$count زیر التواء ٹکٹس کامیابی سے مطابقت پذیر ہو گئے!',
                                                '$count लंबित टिकट सफलतापूर्वक सिंक हो गए!',
                                              )
                                            : _tr(
                                                'يرجى تسجيل الدخول والتحقق من الاتصال للمزامنة.',
                                                'Please sign in and check internet connection to sync.',
                                                'مطابقت کے لیے سائن ان کریں اور انٹرنیٹ چیک کریں۔',
                                                'सिंक करने के लिए कृपया साइन इन करें और इंटरनेट जांचें।',
                                              ),
                                      ),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.sync_rounded, size: 15),
                                label: Text(
                                  _tr('مزامنة', 'Sync', 'مطابقت', 'सिंक'),
                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                        ),
                      Center(
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: _brandBlue.withValues(alpha: 0.08),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.support_agent_rounded, size: 46, color: _brandBlue),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        descText,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF64748B),
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              _tr('تصنيف الملاحظة', 'Feedback Category', 'رائے کی قسم', 'प्रतिक्रिया श्रेणी'),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                            const SizedBox(height: 6),
                            DropdownButtonFormField<String>(
                              value: _selectedType,
                              style: const TextStyle(
                                fontSize: 13,
                                color: Color(0xFF1E293B),
                                fontWeight: FontWeight.w600,
                              ),
                              decoration: _inputDecoration(),
                              items: feedbackTypes.entries
                                  .map(
                                    (entry) => DropdownMenuItem<String>(
                                      value: entry.key,
                                      child: Text(entry.value),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) setState(() => _selectedType = val);
                              },
                            ),
                            const SizedBox(height: 14),
                            Text(
                              _tr('عنوان الملاحظة', 'Feedback Title', 'رائے کا عنوان', 'प्रतिक्रिया शीर्षक'),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _titleController,
                              style: const TextStyle(fontSize: 13),
                              decoration: _inputDecoration(
                                hint: _tr(
                                  'مثال: مشكلة في تصدير التقرير أو اقتراح ميزة',
                                  'e.g. Report export issue or feature suggestion',
                                  'مثلاً: رپورٹ ایکسپورٹ کا مسئلہ یا نئی تجویز',
                                  'उदा: रिपोर्ट निर्यात समस्या या नई सुविधा का सुझाव',
                                ),
                              ),
                              validator: (val) {
                                if (val == null || val.trim().isEmpty) {
                                  return _tr(
                                    'يرجى إدخال عنوان للملاحظة',
                                    'Please enter a title',
                                    'براہ کرم عنوان درج کریں',
                                    'कृपया शीर्षक दर्ज करें',
                                  );
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            Text(
                              _tr('تفاصيل الملاحظة والرسالة', 'Message Details', 'پیغام کی تفصیلات', 'संदेश विवरण'),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _messageController,
                              maxLines: 5,
                              style: const TextStyle(fontSize: 13),
                              decoration: _inputDecoration(
                                hint: _tr(
                                  'اكتب تفاصيل مشكلتك، اقتراحك أو استفسارك هنا ليتمكن فريقنا من مساعدتك...',
                                  'Write details of your problem, suggestion or question here...',
                                  'اپنے مسئلے، تجویز یا سوال کی تفصیلات یہاں لکھیں...',
                                  'अपनी समस्या, सुझाव या प्रश्न का विवरण यहाँ लिखें...',
                                ),
                              ),
                              validator: (val) {
                                if (val == null || val.trim().isEmpty) {
                                  return _tr(
                                    'يرجى كتابة نص الرسالة',
                                    'Please write your message',
                                    'براہ کرم اپنا پیغام لکھیں',
                                    'कृपया अपना संदेश लिखें',
                                  );
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            Text(
                              _tr(
                                'بريدك الإلكتروني (اختياري للتواصل)',
                                'Your Email (Optional)',
                                'آپ کا ای میل (اختیاری)',
                                'आपका ईमेल (वैकल्पिक)',
                              ),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              textDirection: TextDirection.ltr,
                              style: const TextStyle(fontSize: 13),
                              decoration: _inputDecoration(hint: 'example@mail.com'),
                            ),
                            const SizedBox(height: 20),
                            Row(
                              children: [
                                Expanded(
                                  flex: 2,
                                  child: OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      side: const BorderSide(color: _brandBlue, width: 1.2),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      padding: const EdgeInsets.symmetric(vertical: 14),
                                      foregroundColor: _brandBlue,
                                    ),
                                    onPressed: _launchEmailSupport,
                                    icon: const Icon(Icons.alternate_email_rounded, size: 17),
                                    label: Text(
                                      _tr(
                                        'مراسلة بريدية',
                                        'Email Support',
                                        'ای میل سپورٹ',
                                        'ईमेल सहायता',
                                      ),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  flex: 3,
                                  child: ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: _brandBlue,
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      padding: const EdgeInsets.symmetric(vertical: 14),
                                      elevation: 0,
                                    ),
                                    onPressed: _isSubmitting
                                        ? null
                                        : () async {
                                            if (!_formKey.currentState!.validate()) return;
                                            setState(() => _isSubmitting = true);
                                            final isOnlineTransmitted =
                                                await feedbackNotifier.submitFeedback(
                                              type: _selectedType,
                                              title: _titleController.text.trim(),
                                              message: _messageController.text.trim(),
                                              email: _emailController.text.trim().isNotEmpty
                                                  ? _emailController.text.trim()
                                                  : null,
                                            );
                                            if (!mounted) return;
                                            setState(() => _isSubmitting = false);
                                            _showSuccessDialog(context, isOnlineTransmitted);
                                            _titleController.clear();
                                            _messageController.clear();
                                            _emailController.clear();
                                          },
                                    icon: _isSubmitting
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : const Icon(Icons.send_rounded, size: 17),
                                    label: Text(
                                      _tr(
                                        'إنشاء تذكرة جديدة',
                                        'Create Ticket',
                                        'نیا ٹکٹ بنائیں',
                                        'नया टिकट बनाएं',
                                      ),
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      if (feedbacks.isNotEmpty) ...[
                        Text(
                          _tr(
                            '📜 تذاكر الدعم الخاصة بك',
                            '📜 Your Support Tickets',
                            '📜 آپ کے سپورٹ ٹکٹس',
                            '📜 आपके सहायता टिकट',
                          ),
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                        const SizedBox(height: 10),
                        ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: feedbacks.length,
                          itemBuilder: (context, index) {
                            final fb = feedbacks[index];
                            final String typeName =
                                feedbackTypes[fb.feedbackType] ?? fb.feedbackType;
                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: _brandBlue.withValues(alpha: 0.1),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          fb.refCode,
                                          style: const TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.bold,
                                            color: _brandBlue,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          fb.title,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                            color: Color(0xFF1E293B),
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: _statusColor(fb.status).withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(20),
                                        ),
                                        child: Text(
                                          _getTicketStatusLabel(fb.status),
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: _statusColor(fb.status),
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    typeName,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: _brandBlue,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    fb.message,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF475569),
                                      height: 1.4,
                                    ),
                                  ),
                                  if (fb.adminReply != null && fb.adminReply!.trim().isNotEmpty) ...[
                                    const SizedBox(height: 10),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF0FDF4),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: const Color(0xFF059669).withValues(alpha: 0.3),
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            _tr(
                                              'رد الإدارة:',
                                              'Admin Reply:',
                                              'انتظامیہ کا جواب:',
                                              'प्रशासन का उत्तर:',
                                            ),
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFF047857),
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            fb.adminReply!,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: Color(0xFF1E293B),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 8),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        fb.createdAt.toLocal().toString().substring(0, 16),
                                        style: const TextStyle(
                                          fontSize: 10,
                                          color: Color(0xFF94A3B8),
                                        ),
                                      ),
                                      Text(
                                        fb.isSynced
                                            ? _tr('متزامنة ✓', 'Synced ✓', 'مطابقت پذیر ✓', 'सिंक ✓')
                                            : _tr('محلية ⏳', 'Local ⏳', 'مقامی ⏳', 'स्थानीय ⏳'),
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: fb.isSynced ? const Color(0xFF059669) : Colors.orange,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({String? hint}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 11.5, color: Color(0xFF94A3B8)),
      fillColor: const Color(0xFFF8FAFC),
      filled: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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

  Color _statusColor(String status) {
    switch (status) {
      case 'in_progress':
        return _brandBlue;
      case 'closed':
        return const Color(0xFF059669);
      default:
        return const Color(0xFFD97706);
    }
  }

  void _showSuccessDialog(BuildContext context, bool isOnlineTransmitted) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Center(
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isOnlineTransmitted
                      ? Colors.green.withValues(alpha: 0.1)
                      : Colors.orange.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isOnlineTransmitted ? Icons.check_circle_rounded : Icons.hourglass_top_rounded,
                  color: isOnlineTransmitted ? Colors.green : Colors.orange,
                  size: 40,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                isOnlineTransmitted
                    ? _tr(
                        'تم إنشاء التذكرة بنجاح!',
                        'Ticket Created Successfully!',
                        'ٹکٹ کامیابی سے بن گیا!',
                        'टिकट सफलतापूर्वक बनाया गया!',
                      )
                    : _tr(
                        'تم الحفظ محلياً!',
                        'Saved Locally!',
                        'مقامی طور پر محفوظ ہو گیا!',
                        'स्थानीय रूप से सहेजा गया!',
                      ),
                style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
        content: Text(
          isOnlineTransmitted
              ? _tr(
                  'شكراً لتواصلك معنا. تم إرسال التذكرة للإدارة، وسيظهر الرد هنا فور متابعة المشرف.',
                  'Thank you! Your support ticket has been submitted and any admin reply will appear right here.',
                  'آپ کا شکریہ! آپ کا ٹکٹ انتظامیہ کو بھیج دیا گیا ہے اور جواب یہیں ظاہر ہوگا۔',
                  'धन्यवाद! आपका सहायता टिकट सबमिट हो गया है और प्रशासन का उत्तर यहीं दिखाई देगा।',
                )
              : _tr(
                  'تم حفظ التذكرة محلياً لعدم توفر الاتصال أو التصفح كضيف. يمكنك مزامنتها عند تسجيل الدخول والاتصال.',
                  'Saved locally while offline or in guest mode. Sign in when online to sync it.',
                  'آف لائن یا مہمان موڈ میں ہونے کی وجہ سے مقامی طور پر محفوظ کیا گیا۔',
                  'ऑफ़लाइन या अतिथि मोड के कारण स्थानीय रूप से सहेजा गया।',
                ),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, color: Color(0xFF475569), height: 1.5),
        ),
        actions: [
          Center(
            child: SizedBox(
              width: 120,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: isOnlineTransmitted ? _brandBlue : Colors.orange,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: () => Navigator.pop(ctx),
                child: Text(
                  _tr('موافق', 'OK', 'ٹھیک ہے', 'ठीक है'),
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _getTicketStatusLabel(String status) {
    switch (status) {
      case 'in_progress':
        return _tr('قيد المعالجة', 'In Progress', 'زیرِ کارروائی', 'प्रगति में');
      case 'closed':
        return _tr('مغلقة / تم الحل', 'Closed', 'بند / حل شدہ', 'बंद / हल किया गया');
      default:
        return _tr('مفتوحة', 'Open', 'کھلا', 'खुला');
    }
  }
}
