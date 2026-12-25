import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:dr_fix/core/localization/app_translations.dart';
import 'package:dr_fix/main.dart';
import 'package:dr_fix/presentation/providers/auth_provider.dart';
import 'package:dr_fix/presentation/widgets/language_selector_sheet.dart';
import 'package:dr_fix/presentation/screens/comprehensive_design_screen.dart';
import 'package:dr_fix/presentation/screens/engineering_consultations_screen.dart';
import 'package:dr_fix/presentation/screens/engineering_projects_screen.dart';
import 'package:dr_fix/presentation/screens/forum_screen.dart';
import 'package:dr_fix/presentation/screens/home_screen.dart';
import 'package:dr_fix/presentation/screens/login_screen.dart';
import 'package:dr_fix/presentation/screens/motor_rewinding_screen.dart';
import 'package:dr_fix/presentation/screens/technician_break_screen.dart';

/// Live platform statistics model with safe offline defaults.
class PlatformStats {
  final String diagnosticsCount;
  final String avgTimeMinutes;
  final String accuracyPercent;

  const PlatformStats({
    required this.diagnosticsCount,
    required this.avgTimeMinutes,
    required this.accuracyPercent,
  });

  static const PlatformStats defaults = PlatformStats(
    diagnosticsCount: '50,727',
    avgTimeMinutes: '2.4',
    accuracyPercent: '94%',
  );
}

/// Lightweight Firestore provider for portal statistics with instant fallback.
final platformStatsProvider = FutureProvider<PlatformStats>((ref) async {
  if (Firebase.apps.isEmpty) {
    return PlatformStats.defaults;
  }
  try {
    final doc = await FirebaseFirestore.instance
        .collection('app_stats')
        .doc('portal')
        .get()
        .timeout(const Duration(seconds: 3));
    if (!doc.exists || doc.data() == null) {
      return PlatformStats.defaults;
    }
    final data = doc.data()!;
    return PlatformStats(
      diagnosticsCount: data['diagnosticsCount']?.toString() ?? PlatformStats.defaults.diagnosticsCount,
      avgTimeMinutes: data['avgTimeMinutes']?.toString() ?? PlatformStats.defaults.avgTimeMinutes,
      accuracyPercent: data['accuracyPercent']?.toString() ?? PlatformStats.defaults.accuracyPercent,
    );
  } catch (_) {
    return PlatformStats.defaults;
  }
});

class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({Key? key}) : super(key: key);

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen>
    with SingleTickerProviderStateMixin {
  static const Color _brandBlue = Color(0xFF0F75BC);
  static const Color _brandBlueLight = Color(0xFF1988D8);

  late final AnimationController _animationController;
  late final Animation<double> _fadeAnimation;
  late final Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );
    _scaleAnimation = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOutBack),
    );
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void _navigateTo(Widget screen) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );
  }

  void _showLegalDisclaimer(BuildContext context, String lang, bool isRtl) {
    final colorScheme = Theme.of(context).colorScheme;
    showModalBottomSheet(
      context: context,
      backgroundColor: colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Directionality(
        textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.gavel_rounded, color: colorScheme.primary, size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        AppTr.t(
                          lang,
                          ar: 'شروط الاستخدام وإخلاء المسؤولية القانونية',
                          en: 'Terms of Use & Legal Disclaimer',
                          ur: 'استعمال کی شرائط اور قانونی دستبرداری',
                          hi: 'उपयोग की शर्तें और कानूनी अस्वीकरण',
                        ),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: colorScheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  AppTr.t(
                    lang,
                    ar: 'تطبيق Dr Fix يقدم تشخيصات هندسية وإرشادات ميكانيكية مدعومة بالذكاء الاصطناعي لأغراض مساعدة الفنيين وتسهيل الصيانة فقط. هذا التطبيق ليس بديلاً عن الفحص الفني المعتمد والمطابق لمعايير السلامة الصناعية والمصنعية، ويتحمل الفني أو المستخدم المسؤولية الكاملة عن أي عمليات فحص أو صيانة أو تركيب ميداني.',
                    en: 'Dr Fix provides AI-powered engineering diagnostics and mechanical guides for technician assistance and troubleshooting purposes only. This app is not a substitute for certified technical inspection matching official factory safety standards. The technician or user bears full responsibility for any field inspection, maintenance, or installation.',
                    ur: 'Dr Fix تکنیکی ماہرین کی مدد کے لیے AI پر مبنی انجینئرنگ تشخیص اور دیکھ بھال کی رہنمائی فراہم کرتا ہے۔ یہ ایپ سرکاری حفاظتی معیارات کے مطابق مستند فنی معائنے کا متبادل نہیں ہے، اور فیلڈ میں کسی بھی معائنے یا مرمت کی مکمل ذمہ داری صارف یا ٹیکنیشن پر عائد ہوتی ہے۔',
                    hi: 'Dr Fix तकनीशियनों की सहायता के लिए AI-आधारित इंजीनियरिंग निदान और रखरखाव मार्गदर्शन प्रदान करता है। यह ऐप आधिकारिक सुरक्षा मानकों के अनुरूप प्रमाणित तकनीकी निरीक्षण का विकल्प नहीं है, और किसी भी फील्ड निरीक्षण या मरम्मत की पूरी जिम्मेदारी उपयोगकर्ता या तकनीशियन की होती है।',
                  ),
                  style: TextStyle(
                    fontSize: 12.5,
                    color: colorScheme.onSurfaceVariant,
                    height: 1.6,
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final localeState = ref.watch(localeProvider);
    final String lang = localeState.languageCode;
    final bool isRtl = isRtlLocale(localeState);
    final authState = ref.watch(authProvider);
    final statsAsync = ref.watch(platformStatsProvider);
    final colorScheme = Theme.of(context).colorScheme;

    final bool hasRegisteredSession = authState.status == AuthStatus.authenticated &&
        authState.user != null &&
        !authState.user!.isGuest;
    final String userDisplayName = (authState.user?.displayName?.trim().isNotEmpty ?? false)
        ? authState.user!.displayName!.trim()
        : (authState.user?.email ?? AppTr.t(lang, ar: 'حسابي', en: 'My Account', ur: 'میرا اکاؤنٹ', hi: 'मेरा खाता'));

    final PlatformStats stats = statsAsync.valueOrNull ?? PlatformStats.defaults;

    return Directionality(
      textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 18.0, vertical: 16.0),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. الهوية العلوية
                    _buildBrandHeader(lang, colorScheme),
                    const SizedBox(height: 20),

                    // 2. بطاقة المسار الأساسي (عرض كامل في الأعلى)
                    _buildPrimaryDiagnosticCard(lang, colorScheme),
                    const SizedBox(height: 16),

                    // 3. شبكة المسارات الأربعة الإضافية (2×2 متجاوبة)
                    _buildSecondaryTracksGrid(lang, colorScheme),
                    const SizedBox(height: 16),

                    // 4. بطاقتا المجتمع والاستراحة في صف أفقي مدمج ومتجاوب
                    _buildCommunityAndLoungeRow(lang, isRtl, colorScheme),
                    const SizedBox(height: 16),

                    // 5. شريط الإحصائيات الموحد
                    _buildUnifiedStatsBar(lang, colorScheme, stats),
                    const SizedBox(height: 20),

                    // 6. أزرار الدخول (اختصار الجلسة المسجلة + المتابعة كضيف + الدخول/التسجيل)
                    _buildAuthActions(
                      lang: lang,
                      isRtl: isRtl,
                      colorScheme: colorScheme,
                      hasRegisteredSession: hasRegisteredSession,
                      userDisplayName: userDisplayName,
                    ),
                    const SizedBox(height: 18),

                    // 7. التذييل (إخلاء المسؤولية + تبديل اللغة)
                    _buildFooter(lang, isRtl, colorScheme),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGradientPrimaryButton({
    required VoidCallback onPressed,
    required IconData icon,
    required String label,
    double height = 48,
    double fontSize = 14,
  }) {
    final borderRadius = BorderRadius.circular(10);
    return Container(
      width: double.infinity,
      height: height,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_brandBlue, _brandBlueLight],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: borderRadius,
        boxShadow: [
          BoxShadow(
            color: _brandBlue.withValues(alpha: 0.22),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: borderRadius,
        child: InkWell(
          onTap: onPressed,
          borderRadius: borderRadius,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 19, color: Colors.white),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBrandHeader(String lang, ColorScheme colorScheme) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _brandBlue.withValues(alpha: 0.10),
                shape: BoxShape.circle,
                border: Border.all(
                  color: _brandBlue.withValues(alpha: 0.25),
                  width: 2,
                ),
              ),
              child: const Icon(
                Icons.engineering_rounded,
                size: 46,
                color: _brandBlue,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              AppTr.t(
                lang,
                ar: 'Dr Fix - منصتك الهندسية المتكاملة',
                en: 'Dr Fix - Your Integrated Engineering Platform',
                ur: 'Dr Fix - آپ کا مربوط انجینئرنگ پلیٹ فارم',
                hi: 'Dr Fix - आपका एकीकृत इंजीनियरिंग प्लेटफॉर्म',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: _brandBlue,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              AppTr.t(
                lang,
                ar: 'بوابة ذكية تجمع تشخيص الأعطال، الورش التخصصية، التصميم، والمشاريع في مكان واحد',
                en: 'A smart gateway uniting fault diagnostics, specialized workshops, design, and engineering projects',
                ur: 'ایک سمارٹ گیٹ وے جو خرابیوں کی تشخیص، ورکشاپس، ڈیزائن اور انجینئرنگ پروجیکٹس کو یکجا کرتا ہے',
                hi: 'एक स्मार्ट गेटवे जो फॉल्ट डायग्नोस्टिक्स, विशेष वर्कशॉप, डिज़ाइन और इंजीनियरिंग प्रोजेक्ट्स को एक साथ लाता है',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12.5,
                color: Color(0xFF475569),
                fontWeight: FontWeight.w600,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPrimaryDiagnosticCard(String lang, ColorScheme colorScheme) {
    return _InteractivePortalCard(
      accentColor: _brandBlue,
      backgroundColor: Colors.white,
      borderColor: _brandBlue.withValues(alpha: 0.25),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: _brandBlue.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.build_circle_rounded,
                  color: _brandBlue,
                  size: 30,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            AppTr.t(
                              lang,
                              ar: '1. الصيانة والتشخيص',
                              en: '1. Maintenance & Diagnostics',
                              ur: '1. دیکھ بھال اور تشخیص',
                              hi: '1. रखरखाव और निदान',
                            ),
                            textAlign: TextAlign.start,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _StatusBadge(
                          label: AppTr.t(lang, ar: 'متاح الآن', en: 'Available Now', ur: 'دستیاب ہے', hi: 'उपलब्ध है'),
                          color: const Color(0xFF047857),
                          backgroundColor: const Color(0xFFD1FAE5),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      AppTr.t(
                        lang,
                        ar: 'تشخيص الأعطال بالذكاء الاصطناعي والصور والصوت مع تقارير فنية وإرشادات سلامة معتمدة.',
                        en: 'AI-powered fault diagnostics via text, images, and voice with technical reports and safety alerts.',
                        ur: 'متن، تصاویر اور آواز کے ذریعے AI سے خرابیوں کی تشخیص، فنی رپورٹس اور حفاظتی ہدایات کے ساتھ۔',
                        hi: 'टेक्स्ट, फोटो और आवाज़ के माध्यम से AI-आधारित फॉल्ट निदान, तकनीकी रिपोर्ट और सुरक्षा अलर्ट के साथ।',
                      ),
                      textAlign: TextAlign.start,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF475569),
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _buildGradientPrimaryButton(
            onPressed: () => _navigateTo(const HomeScreen()),
            icon: Icons.play_arrow_rounded,
            label: AppTr.t(lang, ar: 'ابدأ التشخيص', en: 'Start Diagnostics', ur: 'تشخیص شروع کریں', hi: 'निदान शुरू करें'),
            height: 46,
            fontSize: 14,
          ),
        ],
      ),
    );
  }

  Widget _buildSecondaryTracksGrid(String lang, ColorScheme colorScheme) {
    final avail = AppTr.t(lang, ar: 'متاح الآن', en: 'Available Now', ur: 'دستیاب ہے', hi: 'उपलब्ध है');
    final cards = [
      _TrackCardData(
        title: AppTr.t(lang, ar: '2. ورشة لف المحركات', en: '2. Motor Rewinding Workshop', ur: '2. موٹر ریوائنڈنگ ورکشاپ', hi: '2. मोटर रिवाइंडिंग वर्कशॉप'),
        subtitle: AppTr.t(
          lang,
          ar: 'حسابات اللف، الأقطاب، وبيانات الموتورات الكهربائية.',
          en: 'Winding calculations, poles, and electric motor specs.',
          ur: 'وائنڈنگ حسابات، پولز اور الیکٹرک موٹر کا ڈیٹا۔',
          hi: 'वाइंडिंग गणना, पोल और इलेक्ट्रिक मोटर डेटा।',
        ),
        badgeLabel: avail,
        badgeColor: const Color(0xFF047857),
        badgeBg: const Color(0xFFD1FAE5),
        buttonLabel: AppTr.t(lang, ar: 'افتح الورشة الآن', en: 'Open Workshop', ur: 'ورکشاپ کھولیں', hi: 'वर्कशॉप खोलें'),
        icon: Icons.settings_suggest_rounded,
        accentColor: const Color(0xFF0284C7),
        onPressed: () => _navigateTo(const MotorRewindingScreen()),
      ),
      _TrackCardData(
        title: AppTr.t(lang, ar: '3. التصميم الهندسي الشامل', en: '3. Engineering Design', ur: '3. جامع انجینئرنگ ڈیزائن', hi: '3. व्यापक इंजीनियरिंग डिज़ाइन'),
        subtitle: AppTr.t(
          lang,
          ar: 'مخططات، مواصفات، ومراجعة التصميمات الفنية.',
          en: 'Schematics, specifications, and technical design review.',
          ur: 'نقشے، تصریحات اور فنی ڈیزائن کا جائزہ۔',
          hi: 'योजनाएं, विनिर्देश और तकनीकी डिज़ाइन समीक्षा।',
        ),
        badgeLabel: avail,
        badgeColor: const Color(0xFF047857),
        badgeBg: const Color(0xFFD1FAE5),
        buttonLabel: AppTr.t(lang, ar: 'افتح الاستوديو الآن', en: 'Open Design Studio', ur: 'اسٹوڈیو کھولیں', hi: 'डिज़ाइन स्टूडियो खोलें'),
        icon: Icons.architecture_rounded,
        accentColor: const Color(0xFF7C3AED),
        onPressed: () => _navigateTo(const ComprehensiveDesignScreen()),
      ),
      _TrackCardData(
        title: AppTr.t(lang, ar: '4. المشاريع الهندسية', en: '4. Engineering Projects', ur: '4. انجینئرنگ پروجیکٹس', hi: '4. इंजीनियरिंग प्रोजेक्ट्स'),
        subtitle: AppTr.t(
          lang,
          ar: 'تخطيط، جداول كميات، ومتابعة تنفيذ المشاريع.',
          en: 'Planning, BOQ estimation, and project execution.',
          ur: 'منصوبہ بندی، BOQ تخمینہ اور عملدرآمد کی نگرانی۔',
          hi: 'योजना, BOQ अनुमान और प्रोजेक्ट निष्पादन।',
        ),
        badgeLabel: avail,
        badgeColor: const Color(0xFF047857),
        badgeBg: const Color(0xFFD1FAE5),
        buttonLabel: AppTr.t(lang, ar: 'افتح المشاريع الآن', en: 'Open Projects', ur: 'پروجیکٹس کھولیں', hi: 'प्रोजेक्ट्स खोलें'),
        icon: Icons.precision_manufacturing_rounded,
        accentColor: const Color(0xFF4F46E5),
        onPressed: () => _navigateTo(const EngineeringProjectsScreen()),
      ),
      _TrackCardData(
        title: AppTr.t(lang, ar: '5. الاستشارات الهندسية', en: '5. Engineering Consultations', ur: '5. انجینئرنگ مشاورت', hi: '5. इंजीनियरिंग परामर्श'),
        subtitle: AppTr.t(
          lang,
          ar: 'استشارات هندسية مجانية وتطوع الخبراء لمساعدتك.',
          en: 'Free engineering consultations & volunteer experts.',
          ur: 'مفت انجینئرنگ مشورے اور ماہرین کی معاونت۔',
          hi: 'निःशुल्क इंजीनियरिंग परामर्श और विशेषज्ञ सहायता।',
        ),
        badgeLabel: avail,
        badgeColor: const Color(0xFF047857),
        badgeBg: const Color(0xFFD1FAE5),
        buttonLabel: AppTr.t(lang, ar: 'اطلب استشارة / تطوع', en: 'Consult / Volunteer', ur: 'مشورہ / رضاکار', hi: 'परामर्श / स्वयंसेवक'),
        icon: Icons.support_agent_rounded,
        accentColor: const Color(0xFF059669),
        onPressed: () => _navigateTo(const EngineeringConsultationsScreen()),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 340) {
          return Column(
            children: [
              for (int i = 0; i < cards.length; i++) ...[
                _buildTrackGridCard(cards[i], colorScheme),
                if (i < cards.length - 1) const SizedBox(height: 12),
              ],
            ],
          );
        }

        return Column(
          children: [
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _buildTrackGridCard(cards[0], colorScheme)),
                  const SizedBox(width: 12),
                  Expanded(child: _buildTrackGridCard(cards[1], colorScheme)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _buildTrackGridCard(cards[2], colorScheme)),
                  const SizedBox(width: 12),
                  Expanded(child: _buildTrackGridCard(cards[3], colorScheme)),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTrackGridCard(_TrackCardData data, ColorScheme colorScheme) {
    return _InteractivePortalCard(
      accentColor: data.accentColor,
      backgroundColor: Colors.white,
      borderColor: const Color(0xFFE2E8F0),
      padding: const EdgeInsets.all(14),
      onTap: data.onPressed,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: data.accentColor.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(data.icon, color: data.accentColor, size: 22),
              ),
              _StatusBadge(
                label: data.badgeLabel,
                color: data.badgeColor,
                backgroundColor: data.badgeBg,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            data.title,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1E293B),
              height: 1.3,
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: Text(
              data.subtitle,
              style: const TextStyle(
                fontSize: 11,
                color: Color(0xFF64748B),
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 36,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: _brandBlue,
                side: BorderSide(color: _brandBlue.withValues(alpha: 0.35)),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: data.onPressed,
              child: Text(
                data.buttonLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCommunityAndLoungeRow(String lang, bool isRtl, ColorScheme colorScheme) {
    final forumCard = _InteractivePortalCard(
      accentColor: Colors.orange,
      backgroundColor: Colors.white,
      borderColor: Colors.orange.withOpacity(0.28),
      padding: const EdgeInsets.all(14),
      onTap: () => _navigateTo(const ForumScreen()),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: Colors.orange.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.forum_rounded, color: Colors.orange, size: 22),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          AppTr.t(lang, ar: 'مجتمع Dr. Fix', en: 'Dr. Fix Community', ur: 'Dr. Fix کمیونٹی', hi: 'Dr. Fix समुदाय'),
                          textAlign: TextAlign.start,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          AppTr.t(lang, ar: 'نقاشات وخبرات الفنيين', en: 'Experts & Q&A Forum', ur: 'ماہرین کے مباحثے اور سوالات', hi: 'विशेषज्ञ चर्चा और प्रश्न-उत्तर'),
                          textAlign: TextAlign.start,
                          style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    isRtl ? Icons.arrow_back_ios_new_rounded : Icons.arrow_forward_ios_rounded,
                    size: 13,
                    color: Colors.orange,
                  ),
                ],
              ),
            );

    final loungeCard = _InteractivePortalCard(
      accentColor: const Color(0xFFD97706),
      backgroundColor: const Color(0xFFFFF7ED),
      borderColor: const Color(0xFFF59E0B).withValues(alpha: 0.32),
      padding: const EdgeInsets.all(14),
      onTap: () => _navigateTo(const TechnicianBreakScreen()),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: const Color(0xFFF59E0B).withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.local_cafe_rounded,
              color: Color(0xFFD97706),
              size: 22,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  AppTr.t(lang, ar: 'استراحة Dr. Fix', en: 'Dr. Fix Lounge', ur: 'Dr. Fix لاؤنج', hi: 'Dr. Fix लाउंज'),
                  textAlign: TextAlign.start,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFB45309),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  AppTr.t(lang, ar: 'ألغاز وتحديات هندسية', en: 'Riddles & Tech Break', ur: 'انجینئرنگ پہیلیاں اور چیلنجز', hi: 'इंजीनियरिंग पहेलियाँ और ब्रेक'),
                  textAlign: TextAlign.start,
                  style: const TextStyle(fontSize: 10.5, color: Color(0xFF78350F)),
                ),
              ],
            ),
          ),
          Icon(
            isRtl ? Icons.arrow_back_ios_new_rounded : Icons.arrow_forward_ios_rounded,
            size: 13,
            color: const Color(0xFFD97706),
          ),
        ],
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 340) {
          return Column(
            children: [
              forumCard,
              const SizedBox(height: 10),
              loungeCard,
            ],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: forumCard),
              const SizedBox(width: 12),
              Expanded(child: loungeCard),
            ],
          ),
        );
      },
    );
  }

  Widget _buildUnifiedStatsBar(
    String lang,
    ColorScheme colorScheme,
    PlatformStats stats,
  ) {
    final avgTimeLabel = '${stats.avgTimeMinutes} ${AppTr.t(lang, ar: 'دقيقة', en: 'min', ur: 'منٹ', hi: 'मिनट')}';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Expanded(
              child: _StatColumn(
                value: stats.diagnosticsCount,
                label: AppTr.t(lang, ar: 'عملية تشخيص', en: 'Diagnostics', ur: 'تشخیصات', hi: 'निदान'),
                color: const Color(0xFF059669),
              ),
            ),
            const VerticalDivider(width: 16, thickness: 1, color: Color(0xFFF1F5F9)),
            Expanded(
              child: _StatColumn(
                value: avgTimeLabel,
                label: AppTr.t(lang, ar: 'متوسط وقت التشخيص', en: 'Avg. Fix Time', ur: 'اوسط وقت', hi: 'औसत समय'),
                color: _brandBlue,
              ),
            ),
            const VerticalDivider(width: 16, thickness: 1, color: Color(0xFFF1F5F9)),
            Expanded(
              child: _StatColumn(
                value: stats.accuracyPercent,
                label: AppTr.t(lang, ar: 'دقة التشخيص', en: 'Accuracy', ur: 'درستگی', hi: 'सटीकता'),
                color: const Color(0xFF4F46E5),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAuthActions({
    required String lang,
    required bool isRtl,
    required ColorScheme colorScheme,
    required bool hasRegisteredSession,
    required String userDisplayName,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasRegisteredSession) ...[
          SizedBox(
            height: 48,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF059669),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () => _navigateTo(const HomeScreen()),
              icon: const Icon(Icons.verified_user_rounded, size: 19),
              label: Text(
                AppTr.t(
                  lang,
                  ar: 'المتابعة باسم $userDisplayName',
                  en: 'Continue as $userDisplayName',
                  ur: '$userDisplayName کے طور پر جاری رکھیں',
                  hi: '$userDisplayName के रूप में जारी रखें',
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        _buildGradientPrimaryButton(
          onPressed: () => _navigateTo(const HomeScreen()),
          icon: isRtl ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded,
          label: AppTr.t(lang, ar: 'المتابعة كضيف', en: 'Continue as Guest', ur: 'مہمان کے طور پر جاری رکھیں', hi: 'अतिथि के रूप में जारी रखें'),
          height: 50,
          fontSize: 14.5,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 44,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E293B),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () => _navigateTo(const LoginScreen(isSignUp: false)),
                  child: Text(
                    AppTr.t(lang, ar: 'الدخول إلى حسابي', en: 'Log In to My Account', ur: 'اپنے اکاؤنٹ میں لاگ ان کریں', hi: 'मेरे खाते में लॉग इन करें'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SizedBox(
                height: 44,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF475569),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () => _navigateTo(const LoginScreen(isSignUp: true)),
                  child: Text(
                    AppTr.t(lang, ar: 'إنشاء حساب', en: 'Create Account', ur: 'اکاؤنٹ بنائیں', hi: 'खाता बनाएं'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildFooter(String lang, bool isRtl, ColorScheme colorScheme) {
    final currentOption = AppTr.optionFor(lang);
    return Column(
      children: [
        TextButton(
          onPressed: () => _showLegalDisclaimer(context, lang, isRtl),
          child: Text(
            AppTr.t(
              lang,
              ar: '⚖️ شروط الاستخدام وإخلاء المسؤولية',
              en: '⚖️ Terms of Use & Legal Disclaimer',
              ur: '⚖️ استعمال کی شرائط اور قانونی دستبرداری',
              hi: '⚖️ उपयोग की शर्तें और कानूनी अस्वीकरण',
            ),
            style: const TextStyle(
              fontSize: 11.5,
              color: Color(0xFF64748B),
              decoration: TextDecoration.underline,
            ),
          ),
        ),
        TextButton.icon(
          onPressed: () => showLanguageSelectorSheet(context, ref),
          icon: const Icon(
            Icons.translate_rounded,
            size: 16,
            color: _brandBlue,
          ),
          label: Text(
            '${currentOption.nativeName} (${currentOption.shortCode})',
            style: const TextStyle(
              fontSize: 12.5,
              color: _brandBlue,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}

class _TrackCardData {
  final String title;
  final String subtitle;
  final String badgeLabel;
  final Color badgeColor;
  final Color badgeBg;
  final String buttonLabel;
  final IconData icon;
  final Color accentColor;
  final VoidCallback onPressed;

  const _TrackCardData({
    required this.title,
    required this.subtitle,
    required this.badgeLabel,
    required this.badgeColor,
    required this.badgeBg,
    required this.buttonLabel,
    required this.icon,
    required this.accentColor,
    required this.onPressed,
  });
}

class _StatusBadge extends StatelessWidget {
  final String label;
  final Color color;
  final Color backgroundColor;

  const _StatusBadge({
    required this.label,
    required this.color,
    required this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }
}

class _StatColumn extends StatelessWidget {
  final String value;
  final String label;
  final Color color;

  const _StatColumn({
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          value,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w900,
            color: color,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: Color(0xFF64748B),
          ),
        ),
      ],
    );
  }
}

/// Stateful hover/tap card replacing inline ValueNotifier creation.
class _InteractivePortalCard extends StatefulWidget {
  final Widget child;
  final Color accentColor;
  final Color backgroundColor;
  final Color borderColor;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  const _InteractivePortalCard({
    required this.child,
    required this.accentColor,
    required this.backgroundColor,
    required this.borderColor,
    required this.padding,
    this.onTap,
  });

  @override
  State<_InteractivePortalCard> createState() => _InteractivePortalCardState();
}

class _InteractivePortalCardState extends State<_InteractivePortalCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(14);
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: widget.backgroundColor,
          borderRadius: borderRadius,
          border: Border.all(
            color: _isHovered
                ? widget.accentColor.withOpacity(0.55)
                : widget.borderColor,
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: _isHovered
                  ? widget.accentColor.withOpacity(0.08)
                  : Colors.black.withOpacity(0.02),
              blurRadius: _isHovered ? 12 : 6,
              offset: Offset(0, _isHovered ? 4 : 2),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: borderRadius,
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: borderRadius,
            child: Padding(
              padding: widget.padding,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}
