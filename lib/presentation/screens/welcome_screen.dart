import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:dr_fix/main.dart';
import 'package:dr_fix/presentation/providers/auth_provider.dart';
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

  void _showLegalDisclaimer(BuildContext context, bool isRtl) {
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
                        isRtl
                            ? 'شروط الاستخدام وإخلاء المسؤولية القانونية'
                            : 'Terms of Use & Legal Disclaimer',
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
                  isRtl
                      ? 'تطبيق Dr Fix يقدم تشخيصات هندسية وإرشادات ميكانيكية مدعومة بالذكاء الاصطناعي لأغراض مساعدة الفنيين وتسهيل الصيانة فقط. هذا التطبيق ليس بديلاً عن الفحص الفني المعتمد والمطابق لمعايير السلامة الصناعية والمصنعية، ويتحمل الفني أو المستخدم المسؤولية الكاملة عن أي عمليات فحص أو صيانة أو تركيب ميداني.'
                      : 'Dr Fix provides AI-powered engineering diagnostics and mechanical guides for technician assistance and troubleshooting purposes only. This app is not a substitute for certified technical inspection matching official factory safety standards. The technician or user bears full responsibility for any field inspection, maintenance, or installation.',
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
    final bool isRtl = localeState.languageCode == 'ar';
    final authState = ref.watch(authProvider);
    final statsAsync = ref.watch(platformStatsProvider);
    final colorScheme = Theme.of(context).colorScheme;

    final bool hasRegisteredSession = authState.status == AuthStatus.authenticated &&
        authState.user != null &&
        !authState.user!.isGuest;
    final String userDisplayName = (authState.user?.displayName?.trim().isNotEmpty ?? false)
        ? authState.user!.displayName!.trim()
        : (authState.user?.email ?? (isRtl ? 'حسابي' : 'My Account'));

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
                    _buildBrandHeader(isRtl, colorScheme),
                    const SizedBox(height: 20),

                    // 2. بطاقة المسار الأساسي (عرض كامل في الأعلى)
                    _buildPrimaryDiagnosticCard(isRtl, colorScheme),
                    const SizedBox(height: 16),

                    // 3. شبكة المسارات الأربعة الإضافية (2×2 متجاوبة)
                    _buildSecondaryTracksGrid(isRtl, colorScheme),
                    const SizedBox(height: 16),

                    // 4. بطاقتا المجتمع والاستراحة في صف أفقي مدمج ومتجاوب
                    _buildCommunityAndLoungeRow(isRtl, colorScheme),
                    const SizedBox(height: 16),

                    // 5. شريط الإحصائيات الموحد
                    _buildUnifiedStatsBar(isRtl, colorScheme, stats),
                    const SizedBox(height: 20),

                    // 6. أزرار الدخول (اختصار الجلسة المسجلة + المتابعة كضيف + الدخول/التسجيل)
                    _buildAuthActions(
                      isRtl: isRtl,
                      colorScheme: colorScheme,
                      hasRegisteredSession: hasRegisteredSession,
                      userDisplayName: userDisplayName,
                    ),
                    const SizedBox(height: 18),

                    // 7. التذييل (إخلاء المسؤولية + تبديل اللغة)
                    _buildFooter(isRtl, colorScheme),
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

  Widget _buildBrandHeader(bool isRtl, ColorScheme colorScheme) {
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
              isRtl
                  ? 'Dr Fix - منصتك الهندسية المتكاملة'
                  : 'Dr Fix - Your Integrated Engineering Platform',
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
              isRtl
                  ? 'بوابة ذكية تجمع تشخيص الأعطال، الورش التخصصية، التصميم، والمشاريع في مكان واحد'
                  : 'A smart gateway uniting fault diagnostics, specialized workshops, design, and engineering projects',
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

  Widget _buildPrimaryDiagnosticCard(bool isRtl, ColorScheme colorScheme) {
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
                            isRtl
                                ? '1. الصيانة والتشخيص'
                                : '1. Maintenance & Diagnostics',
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
                          label: isRtl ? 'متاح الآن' : 'Available Now',
                          color: const Color(0xFF047857),
                          backgroundColor: const Color(0xFFD1FAE5),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isRtl
                          ? 'تشخيص الأعطال بالذكاء الاصطناعي والصور والصوت مع تقارير فنية وإرشادات سلامة معتمدة.'
                          : 'AI-powered fault diagnostics via text, images, and voice with technical reports and safety alerts.',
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
            label: isRtl ? 'ابدأ التشخيص' : 'Start Diagnostics',
            height: 46,
            fontSize: 14,
          ),
        ],
      ),
    );
  }

  Widget _buildSecondaryTracksGrid(bool isRtl, ColorScheme colorScheme) {
    final cards = [
      _TrackCardData(
        title: isRtl ? '2. ورشة لف المحركات' : '2. Motor Rewinding Workshop',
        subtitle: isRtl
            ? 'حسابات اللف، الأقطاب، وبيانات الموتورات الكهربائية.'
            : 'Winding calculations, poles, and electric motor specs.',
        badgeLabel: isRtl ? 'متاح الآن' : 'Available Now',
        badgeColor: const Color(0xFF047857),
        badgeBg: const Color(0xFFD1FAE5),
        buttonLabel: isRtl ? 'افتح الورشة الآن' : 'Open Workshop',
        icon: Icons.settings_suggest_rounded,
        accentColor: const Color(0xFF0284C7),
        onPressed: () => _navigateTo(const MotorRewindingScreen()),
      ),
      _TrackCardData(
        title: isRtl ? '3. التصميم الهندسي الشامل' : '3. Engineering Design',
        subtitle: isRtl
            ? 'مخططات، مواصفات، ومراجعة التصميمات الفنية.'
            : 'Schematics, specifications, and technical design review.',
        badgeLabel: isRtl ? 'متاح الآن' : 'Available Now',
        badgeColor: const Color(0xFF047857),
        badgeBg: const Color(0xFFD1FAE5),
        buttonLabel: isRtl ? 'افتح الاستوديو الآن' : 'Open Design Studio',
        icon: Icons.architecture_rounded,
        accentColor: const Color(0xFF7C3AED),
        onPressed: () => _navigateTo(const ComprehensiveDesignScreen()),
      ),
      _TrackCardData(
        title: isRtl ? '4. المشاريع الهندسية' : '4. Engineering Projects',
        subtitle: isRtl
            ? 'تخطيط، جداول كميات، ومتابعة تنفيذ المشاريع.'
            : 'Planning, BOQ estimation, and project execution.',
        badgeLabel: isRtl ? 'متاح الآن' : 'Available Now',
        badgeColor: const Color(0xFF047857),
        badgeBg: const Color(0xFFD1FAE5),
        buttonLabel: isRtl ? 'افتح المشاريع الآن' : 'Open Projects',
        icon: Icons.precision_manufacturing_rounded,
        accentColor: const Color(0xFF4F46E5),
        onPressed: () => _navigateTo(const EngineeringProjectsScreen()),
      ),
      _TrackCardData(
        title: isRtl ? '5. الاستشارات الهندسية' : '5. Engineering Consultations',
        subtitle: isRtl
            ? 'استشارات هندسية مجانية وتطوع الخبراء لمساعدتك.'
            : 'Free engineering consultations & volunteer experts.',
        badgeLabel: isRtl ? 'متاح الآن' : 'Available Now',
        badgeColor: const Color(0xFF047857),
        badgeBg: const Color(0xFFD1FAE5),
        buttonLabel: isRtl ? 'اطلب استشارة / تطوع' : 'Consult / Volunteer',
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

  Widget _buildCommunityAndLoungeRow(bool isRtl, ColorScheme colorScheme) {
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
                          isRtl ? 'مجتمع Dr. Fix' : 'Dr. Fix Community',
                          textAlign: TextAlign.start,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isRtl ? 'نقاشات وخبرات الفنيين' : 'Experts & Q&A Forum',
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
                  isRtl ? 'استراحة Dr. Fix' : 'Dr. Fix Lounge',
                  textAlign: TextAlign.start,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFB45309),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isRtl ? 'ألغاز وتحديات هندسية' : 'Riddles & Tech Break',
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
    bool isRtl,
    ColorScheme colorScheme,
    PlatformStats stats,
  ) {
    final avgTimeLabel = isRtl
        ? '${stats.avgTimeMinutes} دقيقة'
        : '${stats.avgTimeMinutes} min';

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
                label: isRtl ? 'عملية تشخيص' : 'Diagnostics',
                color: const Color(0xFF059669),
              ),
            ),
            const VerticalDivider(width: 16, thickness: 1, color: Color(0xFFF1F5F9)),
            Expanded(
              child: _StatColumn(
                value: avgTimeLabel,
                label: isRtl ? 'متوسط وقت التشخيص' : 'Avg. Fix Time',
                color: _brandBlue,
              ),
            ),
            const VerticalDivider(width: 16, thickness: 1, color: Color(0xFFF1F5F9)),
            Expanded(
              child: _StatColumn(
                value: stats.accuracyPercent,
                label: isRtl ? 'دقة التشخيص' : 'Accuracy',
                color: const Color(0xFF4F46E5),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAuthActions({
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
                isRtl
                    ? 'المتابعة باسم $userDisplayName'
                    : 'Continue as $userDisplayName',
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
          label: isRtl ? 'المتابعة كضيف' : 'Continue as Guest',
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
                    isRtl ? 'الدخول إلى حسابي' : 'Log In to My Account',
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
                    isRtl ? 'إنشاء حساب' : 'Create Account',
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

  Widget _buildFooter(bool isRtl, ColorScheme colorScheme) {
    return Column(
      children: [
        TextButton(
          onPressed: () => _showLegalDisclaimer(context, isRtl),
          child: Text(
            isRtl
                ? '⚖️ شروط الاستخدام وإخلاء المسؤولية'
                : '⚖️ Terms of Use & Legal Disclaimer',
            style: const TextStyle(
              fontSize: 11.5,
              color: Color(0xFF64748B),
              decoration: TextDecoration.underline,
            ),
          ),
        ),
        TextButton.icon(
          onPressed: () {
            ref.read(localeProvider.notifier).state =
                isRtl ? const Locale('en') : const Locale('ar');
          },
          icon: const Icon(
            Icons.translate_rounded,
            size: 16,
            color: _brandBlue,
          ),
          label: Text(
            isRtl ? 'English' : 'العربية',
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
