import 'dart:async';
import 'package:flutter/material.dart';
import 'package:dr_fix/core/localization/app_translations.dart';

const List<String> _loadingPhrasesAr = [
  "جاري إرسال البيانات والمعلومات الفنية...",
  "جاري إرسال وصف العطل...",
  "جاري إعداد التقرير للحالة...",
  "جاري صياغة الأسباب المحتملة...",
  "جاري ترتيب خطوات الحل...",
  "جاري إعداد تقرير كيف تحافظ على المعدة...",
  "جاري إعداد تقييم المخاطر والسلامة العامة...",
  "جاري إعداد المكونات وقطع الغيار المراد فحصها...",
];

const List<String> _loadingPhrasesEn = [
  "Sending technical data and specifications...",
  "Sending fault description...",
  "Preparing diagnostic case report...",
  "Formulating possible root causes...",
  "Ordering actionable inspection steps...",
  "Preparing preventative maintenance guide...",
  "Preparing safety & OSHA risk assessment...",
  "Listing suspected components and spare parts...",
];

const List<String> _loadingPhrasesUr = [
  "تکنیکی ڈیٹا اور معلومات بھیجی جا رہی ہیں...",
  "خرابی کی تفصیل بھیجی جا رہی ہے...",
  "کیس کی تشخیصی رپورٹ تیار کی جا رہی ہے...",
  "ممکنہ اسباب کا تجزیہ کیا جا رہا ہے...",
  "معائنہ اور حل کے مراحل ترتیب دیے جا رہے ہیں...",
  "مشین کی دیکھ بھال کی رپورٹ تیار کی جا رہی ہے...",
  "حفاظتی اور OSHA خطرات کا جائزہ تیار کیا جا رہا ہے...",
  "مشتبہ پرزہ جات کی فہرست تیار کی جا رہی ہے...",
];

const List<String> _loadingPhrasesHi = [
  "तकनीकी डेटा और जानकारी भेजी जा रही है...",
  "खराबी का विवरण भेजा जा रहा है...",
  "निदान रिपोर्ट तैयार की जा रही है...",
  "संभावित कारणों का विश्लेषण किया जा रहा है...",
  "निरीक्षण और समाधान के चरण व्यवस्थित किए जा रहे हैं...",
  "निवारक रखरखाव मार्गदर्शिका तैयार की जा रही है...",
  "सुरक्षा और OSHA जोखिम मूल्यांकन तैयार किया जा रहा है...",
  "संदिग्ध पुर्जों और घटकों की सूची तैयार की जा रही है...",
];

/// مكون التحميل المعزول لمرحلة التشخيص الذكي مع تبديل دوري للعبارات كل 7 ثوانٍ
class EngineeringDiagnosisLoadingView extends StatefulWidget {
  final bool isRtl;
  final String? langCode;
  const EngineeringDiagnosisLoadingView({
    super.key,
    required this.isRtl,
    this.langCode,
  });

  @override
  State<EngineeringDiagnosisLoadingView> createState() => _EngineeringDiagnosisLoadingViewState();
}

class _EngineeringDiagnosisLoadingViewState extends State<EngineeringDiagnosisLoadingView> {
  int _currentIndex = 0;
  Timer? _timer;

  List<String> _phrasesFor(String code) {
    switch (code) {
      case 'ar':
        return _loadingPhrasesAr;
      case 'ur':
        return _loadingPhrasesUr;
      case 'hi':
        return _loadingPhrasesHi;
      default:
        return _loadingPhrasesEn;
    }
  }

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 7), (_) {
      if (mounted) {
        setState(() {
          _currentIndex = (_currentIndex + 1) % _loadingPhrasesAr.length;
        });
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final code = widget.langCode ?? (widget.isRtl ? 'ar' : 'en');
    final phrase = _phrasesFor(code)[_currentIndex];
    final font = AppTr.fontFamilyFor(code);

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 36.0, horizontal: 24.0),
        child: Container(
          padding: const EdgeInsets.all(24.0),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 52,
                height: 52,
                child: CircularProgressIndicator(
                  strokeWidth: 3.5,
                  color: Color(0xFF0F75BC),
                ),
              ),
              const SizedBox(height: 20),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 600),
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0.0, 0.25),
                      end: Offset.zero,
                    ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
                    child: child,
                  ),
                ),
                child: Text(
                  phrase,
                  key: ValueKey<int>(_currentIndex),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF1E293B),
                    fontFamily: font,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
