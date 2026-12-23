import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

class EngineeringCategory {
  final String id;
  final String titleAr, titleEn;
  final IconData icon;
  final Color themeColor;

  const EngineeringCategory({
    required this.id,
    required this.titleAr,
    required this.titleEn,
    required this.icon,
    required this.themeColor,
  });
}

final List<EngineeringCategory> engineeringCategories = [
  const EngineeringCategory(
    id: '1',
    titleAr: 'أنظمة صناعية',
    titleEn: 'Industrial Systems',
    icon: Icons.precision_manufacturing_rounded,
    themeColor: Colors.blue,
  ),
  const EngineeringCategory(
    id: '2',
    titleAr: 'كهرباء',
    titleEn: 'Electrical',
    icon: Icons.electric_bolt_rounded,
    themeColor: Colors.amber,
  ),
  const EngineeringCategory(
    id: '3',
    titleAr: 'ميكانيك',
    titleEn: 'Mechanical',
    icon: Icons.settings_applications_rounded,
    themeColor: Colors.blueGrey,
  ),
  const EngineeringCategory(
    id: '4',
    titleAr: 'أنظمة هيدروليك',
    titleEn: 'Hydraulics',
    icon: Icons.water_drop_rounded,
    themeColor: Colors.indigo,
  ),
  const EngineeringCategory(
    id: '5',
    titleAr: 'أجهزة منزلية',
    titleEn: 'Home Appliances',
    icon: Icons.kitchen_rounded,
    themeColor: Colors.deepOrange,
  ),
  const EngineeringCategory(
    id: '6',
    titleAr: 'تكييف وتبريد',
    titleEn: 'HVAC',
    icon: Icons.ac_unit_rounded,
    themeColor: Colors.cyan,
  ),
  const EngineeringCategory(
    id: '7',
    titleAr: 'سيارات ومركبات',
    titleEn: 'Automotive',
    icon: Icons.time_to_leave_rounded,
    themeColor: Colors.red,
  ),
  const EngineeringCategory(
    id: '8',
    titleAr: 'هواتف ذكية وأجهزة لوحية',
    titleEn: 'Smartphones & Mobile Devices',
    icon: Icons.smartphone_rounded,
    themeColor: Colors.teal,
  ),
  const EngineeringCategory(
    id: '9',
    titleAr: 'أخرى',
    titleEn: 'Other',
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
    final bool isRtl = localeState.languageCode == 'ar';
    final searchQuery = ref.watch(homeSearchQueryProvider);
    final authState = ref.watch(authProvider);

    final bool hasRegisteredUser = authState.status == AuthStatus.authenticated &&
        authState.user != null &&
        !authState.user!.isGuest;
    final String userName = (authState.user?.displayName?.trim().isNotEmpty ?? false)
        ? authState.user!.displayName!.trim()
        : (isRtl ? 'ضيفنا الكريم' : 'Guest');

    final filteredCategories = engineeringCategories.where((category) {
      final title = isRtl ? category.titleAr : category.titleEn;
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
              tooltip: isRtl ? 'القائمة الجانبية' : 'Menu',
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
              icon: const Icon(Icons.history_rounded, color: _brandBlue),
              tooltip: isRtl ? 'سجل الفحوصات' : 'History',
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
                      isRtl: isRtl,
                      hasRegisteredUser: hasRegisteredUser,
                      userName: userName,
                    ),
                    const SizedBox(height: 18),

                    // 2. قسم المسارات الهندسية الخمسة
                    _buildSectionTitle(
                      icon: Icons.hub_rounded,
                      title: isRtl ? 'المسارات الهندسية' : 'Engineering Tracks',
                    ),
                    const SizedBox(height: 10),
                    _buildEngineeringTracksRow(context, isRtl),
                    const SizedBox(height: 18),

                    // 3. شريط البحث الفوري
                    _buildSearchBar(ref, isRtl),
                    const SizedBox(height: 18),

                    // 4. عنوان أقسام الصيانة والتشخيص والشبكة المتجاوبة (9 بطاقات)
                    _buildSectionTitle(
                      icon: Icons.grid_view_rounded,
                      title: isRtl
                          ? 'أقسام الصيانة والتشخيص'
                          : 'Maintenance & Diagnostics Categories',
                    ),
                    const SizedBox(height: 10),
                    _buildCategoriesGrid(context, isRtl, filteredCategories),
                  ],
                ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: _buildBottomNav(context, isRtl),
      ),
    );
  }

  Widget _buildWelcomeBanner({
    required bool isRtl,
    required bool hasRegisteredUser,
    required String userName,
  }) {
    final greeting = hasRegisteredUser
        ? (isRtl ? 'مرحباً بعودتك، $userName' : 'Welcome back, $userName')
        : (isRtl ? 'مرحباً بك في Dr. Fix' : 'Welcome to Dr. Fix');
    final subtitle = isRtl
        ? 'اختر مسارك الهندسي أو ابحث مباشرة عن الجهاز لبدء التشخيص الذكي'
        : 'Choose your engineering track or search a system to start smart diagnostics';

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

  Widget _buildEngineeringTracksRow(BuildContext context, bool isRtl) {
    final tracks = [
      _HomeTrackItem(
        title: isRtl ? '1. الصيانة والتشخيص' : '1. Diagnostics',
        badge: isRtl ? 'مفعّل' : 'Active',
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
                isRtl
                    ? 'مسار الصيانة والتشخيص مفعّل — اختر قسماً بالأسفل للبدء'
                    : 'Diagnostics track active — select a category below to start',
              ),
            ),
          );
        },
      ),
      _HomeTrackItem(
        title: isRtl ? '2. ورشة لف المحركات' : '2. Motor Rewinding',
        badge: isRtl ? 'متاح الآن' : 'Available Now',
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
        title: isRtl ? '3. التصميم الهندسي' : '3. Eng. Design',
        badge: isRtl ? 'متاح الآن' : 'Available Now',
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
        title: isRtl ? '4. المشاريع الهندسية' : '4. Eng. Projects',
        badge: isRtl ? 'متاح الآن' : 'Available Now',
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
        title: isRtl ? '5. الاستشارات الهندسية' : '5. Consultations',
        badge: isRtl ? 'مجاني' : 'Free',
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

  Widget _buildSearchBar(WidgetRef ref, bool isRtl) {
    final searchHint = isRtl
        ? 'ابحث عن المشكلة أو القسم الهندسي...'
        : 'Search for a fault or category...';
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
            isRtl ? 'لا توجد أقسام تطابق بحثك' : 'No categories match your search',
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
    bool isRtl,
    EngineeringCategory category,
  ) {
    final String categoryTitle = isRtl ? category.titleAr : category.titleEn;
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

  Widget _buildBottomNav(BuildContext context, bool isRtl) {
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
                    label: isRtl ? 'الرئيسية' : 'Home',
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.assignment_outlined, color: Color(0xFF64748B)),
                    selectedIcon: const Icon(Icons.assignment_rounded, color: _brandBlue),
                    label: isRtl ? 'تقارير' : 'Reports',
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.forum_outlined, color: Color(0xFF64748B)),
                    selectedIcon: const Icon(Icons.forum_rounded, color: _brandBlue),
                    label: isRtl ? 'المجتمع' : 'Community',
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.local_cafe_outlined, color: Color(0xFF64748B)),
                    selectedIcon: const Icon(Icons.local_cafe_rounded, color: _brandBlue),
                    label: isRtl ? 'استراحة Dr. Fix' : 'Lounge',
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
