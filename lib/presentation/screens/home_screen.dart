import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:dr_fix/core/localization/app_translations.dart';
import 'package:dr_fix/main.dart';
import 'package:dr_fix/presentation/providers/auth_provider.dart';
import 'package:dr_fix/presentation/screens/comprehensive_design_screen.dart';
import 'package:dr_fix/presentation/screens/device_info_screen.dart';
import 'package:dr_fix/presentation/screens/engineering_consultations_screen.dart';
import 'package:dr_fix/presentation/screens/engineering_projects_screen.dart';
import 'package:dr_fix/presentation/screens/engineering_tracks_sheets.dart';
import 'package:dr_fix/presentation/screens/forum_screen.dart';
import 'package:dr_fix/presentation/screens/history_screen.dart';
import 'package:dr_fix/presentation/screens/motor_rewinding_screen.dart';
import 'package:dr_fix/presentation/screens/technician_break_screen.dart';
import 'package:dr_fix/presentation/widgets/custom_drawer.dart';
import 'package:dr_fix/presentation/widgets/language_selector_sheet.dart';

class EngineeringCategory {
  final String id;
  final String titleAr, titleEn, titleUr, titleHi;
  final IconData icon;
  final Color themeColor;

  const EngineeringCategory({
    required this.id,
    required this.titleAr,
    required this.titleEn,
    required this.titleUr,
    required this.titleHi,
    required this.icon,
    required this.themeColor,
  });

  String titleFor(String langCode) =>
      AppTr.t(langCode, ar: titleAr, en: titleEn, ur: titleUr, hi: titleHi);
}

final List<EngineeringCategory> engineeringCategories = [
  const EngineeringCategory(
    id: '1',
    titleAr: 'أنظمة صناعية',
    titleEn: 'Industrial Systems',
    titleUr: 'صنعتی نظام',
    titleHi: 'औद्योगिक प्रणालियाँ',
    icon: Icons.precision_manufacturing_rounded,
    themeColor: Colors.blue,
  ),
  const EngineeringCategory(
    id: '2',
    titleAr: 'كهرباء',
    titleEn: 'Electrical',
    titleUr: 'الیکٹریکل',
    titleHi: 'इलेक्ट्रिकल',
    icon: Icons.electric_bolt_rounded,
    themeColor: Colors.amber,
  ),
  const EngineeringCategory(
    id: '3',
    titleAr: 'ميكانيك',
    titleEn: 'Mechanical',
    titleUr: 'مکینیکل',
    titleHi: 'मैकेनिकल',
    icon: Icons.settings_applications_rounded,
    themeColor: Colors.blueGrey,
  ),
  const EngineeringCategory(
    id: '4',
    titleAr: 'أنظمة هيدروليك',
    titleEn: 'Hydraulics',
    titleUr: 'ہائیڈرولک نظام',
    titleHi: 'हाइड्रोलिक्स',
    icon: Icons.water_drop_rounded,
    themeColor: Colors.indigo,
  ),
  const EngineeringCategory(
    id: '5',
    titleAr: 'أجهزة منزلية',
    titleEn: 'Home Appliances',
    titleUr: 'گھریلو آلات',
    titleHi: 'घरेलू उपकरण',
    icon: Icons.kitchen_rounded,
    themeColor: Colors.deepOrange,
  ),
  const EngineeringCategory(
    id: '6',
    titleAr: 'تكييف وتبريد',
    titleEn: 'HVAC',
    titleUr: 'ایئر کنڈیشننگ اور کولنگ',
    titleHi: 'एसी और कूलिंग (HVAC)',
    icon: Icons.ac_unit_rounded,
    themeColor: Colors.cyan,
  ),
  const EngineeringCategory(
    id: '7',
    titleAr: 'سيارات ومركبات',
    titleEn: 'Automotive',
    titleUr: 'گاڑیاں اور آٹوموٹیو',
    titleHi: 'ऑटोमोबाइल और वाहन',
    icon: Icons.time_to_leave_rounded,
    themeColor: Colors.red,
  ),
  const EngineeringCategory(
    id: '8',
    titleAr: 'هواتف ذكية وأجهزة لوحية',
    titleEn: 'Smartphones & Mobile Devices',
    titleUr: 'اسمارٹ فونز اور ٹیبلٹس',
    titleHi: 'स्मार्टफोन और टैबलेट',
    icon: Icons.smartphone_rounded,
    themeColor: Colors.teal,
  ),
  const EngineeringCategory(
    id: '9',
    titleAr: 'أخرى',
    titleEn: 'Other',
    titleUr: 'دیگر',
    titleHi: 'अन्य',
    icon: Icons.more_horiz_rounded,
    themeColor: Colors.purple,
  ),
];

final homeSearchQueryProvider = StateProvider<String>((ref) => '');

class HomeScreen extends ConsumerWidget {
  const HomeScreen({Key? key}) : super(key: key);

  static const Color _brandBlue = EngineeringTracksSheets.brandBlue;
  static const Color _brandBlueLight = EngineeringTracksSheets.brandBlueLight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final localeState = ref.watch(localeProvider);
    final String lang = localeState.languageCode;
    final bool isRtl = isRtlLocale(localeState);
    final searchQuery = ref.watch(homeSearchQueryProvider);
    final authState = ref.watch(authProvider);

    final currentUser = authState.user;
    final bool hasRegisteredUser = authState.status == AuthStatus.authenticated &&
        currentUser != null &&
        !currentUser.isGuest;
    final String? rawDisplayName = currentUser?.displayName?.trim();
    final String userName = (rawDisplayName != null && rawDisplayName.isNotEmpty)
        ? rawDisplayName
        : AppTr.t(lang, ar: 'ضيفنا الكريم', en: 'Guest', ur: 'معزز مہمان', hi: 'अतिथि');

    final filteredCategories = engineeringCategories.where((category) {
      final title = category.titleFor(lang);
      return searchQuery.isEmpty ||
          title.toLowerCase().contains(searchQuery.toLowerCase());
    }).toList();

    return Directionality(
      textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0.5,
          centerTitle: true,
          leading: Builder(
            builder: (ctx) => IconButton(
              icon: const Icon(Icons.menu_rounded, color: Color(0xFF1E293B)),
              tooltip: AppTr.t(lang, ar: 'القائمة الجانبية', en: 'Menu', ur: 'مینو', hi: 'मेनू'),
              onPressed: () => Scaffold.of(ctx).openDrawer(),
            ),
          ),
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
                  Icons.engineering_rounded,
                  color: _brandBlue,
                  size: 18,
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'Dr. Fix',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 17,
                  color: _brandBlue,
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.translate_rounded, color: _brandBlue),
              tooltip: AppTr.t(lang, ar: 'تغيير اللغة', en: 'Language', ur: 'زبان تبدیل کریں', hi: 'भाषा बदलें'),
              onPressed: () => showLanguageSelectorSheet(context, ref),
            ),
            IconButton(
              icon: const Icon(Icons.history_rounded, color: _brandBlue),
              tooltip: AppTr.t(lang, ar: 'سجل الفحوصات', en: 'History', ur: 'سابقہ ریکارڈ', hi: 'इतिहास'),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const HistoryScreen()),
                );
              },
            ),
          ],
        ),
        drawer: const CustomAppDrawer(),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 16.0),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. البطاقة الترحيبية العلوية (Banner)
                    _buildWelcomeBanner(
                      lang: lang,
                      hasRegisteredUser: hasRegisteredUser,
                      userName: userName,
                    ),
                    const SizedBox(height: 18),

                    // 2. قسم المسارات الهندسية الخمسة
                    _buildSectionTitle(
                      icon: Icons.hub_rounded,
                      title: AppTr.t(lang, ar: 'المسارات الهندسية', en: 'Engineering Tracks', ur: 'انجینئرنگ ٹریکس', hi: 'इंजीनियरिंग ट्रैक्स'),
                    ),
                    const SizedBox(height: 10),
                    _buildEngineeringTracksRow(context, lang),
                    const SizedBox(height: 18),

                    // 3. شريط البحث الفوري
                    _buildSearchBar(ref, lang),
                    const SizedBox(height: 18),

                    // 4. عنوان أقسام الصيانة والتشخيص والشبكة المتجاوبة (9 بطاقات)
                    _buildSectionTitle(
                      icon: Icons.grid_view_rounded,
                      title: AppTr.t(
                        lang,
                        ar: 'أقسام الصيانة والتشخيص',
                        en: 'Maintenance & Diagnostics Categories',
                        ur: 'دیکھ بھال اور تشخیص کے شعبے',
                        hi: 'रखरखाव और निदान श्रेणियाँ',
                      ),
                    ),
                    const SizedBox(height: 10),
                    _buildCategoriesGrid(context, lang, isRtl, filteredCategories),
                  ],
                ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: _buildBottomNav(context, lang),
      ),
    );
  }

  Widget _buildWelcomeBanner({
    required String lang,
    required bool hasRegisteredUser,
    required String userName,
  }) {
    final greeting = hasRegisteredUser
        ? AppTr.t(
            lang,
            ar: 'مرحباً بعودتك، $userName',
            en: 'Welcome back, $userName',
            ur: 'واپسی پر خوش آمدید، $userName',
            hi: 'वापसी पर स्वागत है, $userName',
          )
        : AppTr.t(
            lang,
            ar: 'مرحباً بك في Dr. Fix',
            en: 'Welcome to Dr. Fix',
            ur: 'Dr. Fix میں خوش آمدید',
            hi: 'Dr. Fix में आपका स्वागत है',
          );
    final subtitle = AppTr.t(
      lang,
      ar: 'اختر مسارك الهندسي أو ابحث مباشرة عن الجهاز لبدء التشخيص الذكي',
      en: 'Choose your engineering track or search a system to start smart diagnostics',
      ur: 'اپنا انجینئرنگ ٹریک منتخب کریں یا سمارٹ تشخیص شروع کرنے کے لیے سسٹم تلاش کریں',
      hi: 'अपना इंजीनियरिंग ट्रैक चुनें या स्मार्ट निदान शुरू करने के लिए सिस्टम खोजें',
    );

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_brandBlue, _brandBlueLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: _brandBlue.withValues(alpha: 0.22),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.build_circle_rounded,
              color: Colors.white,
              size: 30,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  greeting,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withValues(alpha: 0.92),
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle({required IconData icon, required String title}) {
    return Row(
      children: [
        Icon(icon, size: 18, color: _brandBlue),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFF1E293B),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEngineeringTracksRow(BuildContext context, String lang) {
    final avail = AppTr.t(lang, ar: 'متاح الآن', en: 'Available Now', ur: 'دستیاب', hi: 'उपलब्ध');
    final tracks = [
      _HomeTrackItem(
        title: AppTr.t(lang, ar: '1. الصيانة والتشخيص', en: '1. Diagnostics', ur: '1. تشخیص', hi: '1. निदान'),
        badge: AppTr.t(lang, ar: 'مفعّل', en: 'Active', ur: 'فعال', hi: 'सक्रिय'),
        badgeColor: Colors.white,
        badgeBg: Colors.white.withValues(alpha: 0.22),
        icon: Icons.build_circle_rounded,
        accentColor: _brandBlue,
        isActive: true,
        onTap: () {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 2),
              backgroundColor: _brandBlue,
              content: Text(
                AppTr.t(
                  lang,
                  ar: 'مسار الصيانة والتشخيص مفعّل — اختر قسماً بالأسفل للبدء',
                  en: 'Diagnostics track active — select a category below to start',
                  ur: 'تشخیصی ٹریک فعال ہے — شروع کرنے کے لیے نیچے کوئی شعبہ منتخب کریں',
                  hi: 'निदान ट्रैक सक्रिय है — शुरू करने के लिए नीचे एक श्रेणी चुनें',
                ),
              ),
            ),
          );
        },
      ),
      _HomeTrackItem(
        title: AppTr.t(lang, ar: '2. ورشة لف المحركات', en: '2. Motor Rewinding', ur: '2. موٹر ریوائنڈنگ', hi: '2. मोटर रिवाइंडिंग'),
        badge: avail,
        badgeColor: const Color(0xFF047857),
        badgeBg: const Color(0xFFD1FAE5),
        icon: Icons.settings_suggest_rounded,
        accentColor: const Color(0xFF0284C7),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const MotorRewindingScreen()),
          );
        },
      ),
      _HomeTrackItem(
        title: AppTr.t(lang, ar: '3. التصميم الهندسي', en: '3. Eng. Design', ur: '3. انجینئرنگ ڈیزائن', hi: '3. इंजीनियरिंग डिज़ाइन'),
        badge: avail,
        badgeColor: const Color(0xFF047857),
        badgeBg: const Color(0xFFD1FAE5),
        icon: Icons.architecture_rounded,
        accentColor: const Color(0xFF7C3AED),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ComprehensiveDesignScreen()),
          );
        },
      ),
      _HomeTrackItem(
        title: AppTr.t(lang, ar: '4. المشاريع الهندسية', en: '4. Eng. Projects', ur: '4. پروجیکٹس', hi: '4. प्रोजेक्ट्स'),
        badge: avail,
        badgeColor: const Color(0xFF047857),
        badgeBg: const Color(0xFFD1FAE5),
        icon: Icons.precision_manufacturing_rounded,
        accentColor: const Color(0xFF4F46E5),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const EngineeringProjectsScreen()),
          );
        },
      ),
      _HomeTrackItem(
        title: AppTr.t(lang, ar: '5. الاستشارات الهندسية', en: '5. Consultations', ur: '5. مشاورت', hi: '5. परामर्श'),
        badge: AppTr.t(lang, ar: 'مجاني', en: 'Free', ur: 'مفت', hi: 'निःशुल्क'),
        badgeColor: const Color(0xFF047857),
        badgeBg: const Color(0xFFD1FAE5),
        icon: Icons.support_agent_rounded,
        accentColor: const Color(0xFF059669),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => const EngineeringConsultationsScreen()),
          );
        },
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 520) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (int i = 0; i < tracks.length; i++) ...[
                  Expanded(child: _buildTrackChipCard(tracks[i], isCompact: true)),
                  if (i < tracks.length - 1) const SizedBox(width: 8),
                ],
              ],
            ),
          );
        }

        // على شاشات الموبايل الضيقة (< 520dp): شبكة مدمجة من صفين (3 بطاقات + بطاقتين)
        return Column(
          children: [
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _buildTrackChipCard(tracks[0], isCompact: true)),
                  const SizedBox(width: 8),
                  Expanded(child: _buildTrackChipCard(tracks[1], isCompact: true)),
                  const SizedBox(width: 8),
                  Expanded(child: _buildTrackChipCard(tracks[2], isCompact: true)),
                ],
              ),
            ),
            const SizedBox(height: 8),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _buildTrackChipCard(tracks[3])),
                  const SizedBox(width: 8),
                  Expanded(child: _buildTrackChipCard(tracks[4])),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTrackChipCard(_HomeTrackItem item, {bool isCompact = false}) {
    final borderRadius = BorderRadius.circular(14);
    return Container(
      decoration: BoxDecoration(
        color: item.isActive ? _brandBlue : Colors.white,
        borderRadius: borderRadius,
        border: Border.all(
          color: item.isActive ? _brandBlue : const Color(0xFFE2E8F0),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: item.isActive
                ? _brandBlue.withValues(alpha: 0.18)
                : Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: borderRadius,
        child: InkWell(
          onTap: item.onTap,
          borderRadius: borderRadius,
          child: Padding(
            padding: EdgeInsets.all(isCompact ? 10 : 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: EdgeInsets.all(isCompact ? 6 : 7),
                      decoration: BoxDecoration(
                        color: item.isActive
                            ? Colors.white.withValues(alpha: 0.18)
                            : item.accentColor.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Icon(
                        item.icon,
                        size: isCompact ? 16 : 18,
                        color: item.isActive ? Colors.white : item.accentColor,
                      ),
                    ),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: item.badgeBg,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          item.badge,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            color: item.badgeColor,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: isCompact ? 11 : 12,
                    fontWeight: FontWeight.bold,
                    color: item.isActive ? Colors.white : const Color(0xFF1E293B),
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSearchBar(WidgetRef ref, String lang) {
    final searchHint = AppTr.t(
      lang,
      ar: 'ابحث عن المشكلة أو القسم الهندسي...',
      en: 'Search for a fault or category...',
      ur: 'خرابی یا شعبہ تلاش کریں...',
      hi: 'फॉल्ट या श्रेणी खोजें...',
    );
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: TextField(
        onChanged: (val) => ref.read(homeSearchQueryProvider.notifier).state = val,
        style: const TextStyle(fontSize: 13, color: Color(0xFF1E293B)),
        decoration: InputDecoration(
          hintText: searchHint,
          hintStyle: const TextStyle(color: Color(0xFF64748B), fontSize: 12.5),
          border: InputBorder.none,
          prefixIcon: const Icon(Icons.search_rounded, color: _brandBlue, size: 20),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        ),
      ),
    );
  }

  Widget _buildCategoriesGrid(
    BuildContext context,
    String lang,
    bool isRtl,
    List<EngineeringCategory> categories,
  ) {
    if (categories.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Center(
          child: Text(
            AppTr.t(
              lang,
              ar: 'لا توجد أقسام تطابق بحثك',
              en: 'No categories match your search',
              ur: 'آپ کی تلاش سے کوئی شعبہ مطابقت نہیں رکھتا',
              hi: 'आपकी खोज से कोई श्रेणी मेल नहीं खाती',
            ),
            style: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final int crossAxisCount = constraints.maxWidth >= 520 ? 3 : 2;
        final List<Widget> rows = [];

        for (int i = 0; i < categories.length; i += crossAxisCount) {
          final List<Widget> rowChildren = [];
          for (int j = 0; j < crossAxisCount; j++) {
            final index = i + j;
            if (index < categories.length) {
              rowChildren.add(
                Expanded(
                  child: _buildCategoryCard(
                    context,
                    lang,
                    isRtl,
                    categories[index],
                  ),
                ),
              );
            } else {
              rowChildren.add(const Expanded(child: SizedBox.shrink()));
            }
            if (j < crossAxisCount - 1) {
              rowChildren.add(const SizedBox(width: 10));
            }
          }
          rows.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: rowChildren,
              ),
            ),
          );
          if (i + crossAxisCount < categories.length) {
            rows.add(const SizedBox(height: 10));
          }
        }

        return Column(children: rows);
      },
    );
  }

  Widget _buildCategoryCard(
    BuildContext context,
    String lang,
    bool isRtl,
    EngineeringCategory category,
  ) {
    final String categoryTitle = category.titleFor(lang);
    final borderRadius = BorderRadius.circular(14);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: borderRadius,
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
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
                builder: (_) => DeviceInfoScreen(categoryName: categoryTitle),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: category.themeColor.withValues(alpha: 0.12),
                  child: Icon(
                    category.icon,
                    size: 19,
                    color: category.themeColor,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    categoryTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1E293B),
                      height: 1.3,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  isRtl
                      ? Icons.arrow_back_ios_new_rounded
                      : Icons.arrow_forward_ios_rounded,
                  size: 13,
                  color: const Color(0xFF64748B),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNav(BuildContext context, String lang) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1.0,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: NavigationBarTheme(
              data: NavigationBarThemeData(
                labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>((states) {
                  final isSelected = states.contains(WidgetState.selected);
                  return TextStyle(
                    fontSize: 11,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                    color: isSelected ? _brandBlue : const Color(0xFF64748B),
                    overflow: TextOverflow.ellipsis,
                  );
                }),
              ),
              child: NavigationBar(
                backgroundColor: Colors.white,
                surfaceTintColor: Colors.transparent,
                elevation: 0,
                height: 74,
                selectedIndex: 0,
                indicatorColor: _brandBlue.withValues(alpha: 0.12),
                labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                onDestinationSelected: (index) {
                  if (index == 1) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const HistoryScreen()),
                    );
                  } else if (index == 2) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ForumScreen()),
                    );
                  } else if (index == 3) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const TechnicianBreakScreen()),
                    );
                  }
                },
                destinations: [
                  NavigationDestination(
                    icon: const Icon(Icons.home_outlined, color: Color(0xFF64748B)),
                    selectedIcon: const Icon(Icons.home_rounded, color: _brandBlue),
                    label: AppTr.t(lang, ar: 'الرئيسية', en: 'Home', ur: 'ہوم', hi: 'होम'),
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.assignment_outlined, color: Color(0xFF64748B)),
                    selectedIcon: const Icon(Icons.assignment_rounded, color: _brandBlue),
                    label: AppTr.t(lang, ar: 'تقارير', en: 'Reports', ur: 'رپورٹس', hi: 'रिपोर्ट्स'),
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.forum_outlined, color: Color(0xFF64748B)),
                    selectedIcon: const Icon(Icons.forum_rounded, color: _brandBlue),
                    label: AppTr.t(lang, ar: 'المجتمع', en: 'Community', ur: 'کمیونٹی', hi: 'समुदाय'),
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.local_cafe_outlined, color: Color(0xFF64748B)),
                    selectedIcon: const Icon(Icons.local_cafe_rounded, color: _brandBlue),
                    label: AppTr.t(lang, ar: 'استراحة Dr. Fix', en: 'Lounge', ur: 'لاؤنج', hi: 'लाउंज'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeTrackItem {
  final String title;
  final String badge;
  final Color badgeColor;
  final Color badgeBg;
  final IconData icon;
  final Color accentColor;
  final bool isActive;
  final VoidCallback onTap;

  const _HomeTrackItem({
    required this.title,
    required this.badge,
    required this.badgeColor,
    required this.badgeBg,
    required this.icon,
    required this.accentColor,
    this.isActive = false,
    required this.onTap,
  });
}
