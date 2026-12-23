import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:dr_fix/main.dart';
import 'package:dr_fix/presentation/widgets/custom_drawer.dart';

class PartsStoresScreen extends ConsumerStatefulWidget {
  final String? initialCategory;
  const PartsStoresScreen({super.key, this.initialCategory});

  @override
  ConsumerState<PartsStoresScreen> createState() => _PartsStoresScreenState();
}

class _PartsStoresScreenState extends ConsumerState<PartsStoresScreen> {
  static const Color _brandBlue = Color(0xFF0F75BC);
  static const Color _brandBlueLight = Color(0xFF1988D8);

  String _selectedCategoryId = '2';
  final TextEditingController _customQueryCtrl = TextEditingController();

  final List<Map<String, dynamic>> _categories = [
    {
      'id': '1',
      'titleAr': 'أنظمة صناعية',
      'titleEn': 'Industrial Systems',
      'queryAr': 'شركات معدات وقطع غيار صناعية قريبة مني',
      'queryEn': 'Industrial equipment spare parts suppliers near me',
      'icon': Icons.precision_manufacturing_rounded,
      'color': Colors.blue,
    },
    {
      'id': '2',
      'titleAr': 'كهرباء',
      'titleEn': 'Electrical',
      'queryAr': 'محلات قطع غيار كهربائية وأسلاك لف قريبة مني',
      'queryEn': 'Electrical spare parts and winding wire suppliers near me',
      'icon': Icons.electric_bolt_rounded,
      'color': Colors.amber,
    },
    {
      'id': '3',
      'titleAr': 'ميكانيك',
      'titleEn': 'Mechanical',
      'queryAr': 'محلات قطع غيار ميكانيكية ورولمان بلي قريبة مني',
      'queryEn': 'Mechanical spare parts and bearings shop near me',
      'icon': Icons.settings_applications_rounded,
      'color': Colors.blueGrey,
    },
    {
      'id': '4',
      'titleAr': 'أنظمة هيدروليك',
      'titleEn': 'Hydraulics',
      'queryAr': 'شركات قطع غيار وخراطيم هيدروليك قريبة مني',
      'queryEn': 'Hydraulic hoses and spare parts suppliers near me',
      'icon': Icons.water_drop_rounded,
      'color': Colors.indigo,
    },
    {
      'id': '5',
      'titleAr': 'أجهزة منزلية',
      'titleEn': 'Home Appliances',
      'queryAr': 'محلات قطع غيار أجهزة منزلية وصيانة غسالات وثلاجات قريبة مني',
      'queryEn': 'Home appliance spare parts and repair shop near me',
      'icon': Icons.kitchen_rounded,
      'color': Colors.deepOrange,
    },
    {
      'id': '6',
      'titleAr': 'تكييف وتبريد',
      'titleEn': 'HVAC',
      'queryAr': 'محلات قطع غيار تكييف وتبريد وفريون قريبة مني',
      'queryEn': 'HVAC and air conditioning spare parts near me',
      'icon': Icons.ac_unit_rounded,
      'color': Colors.cyan,
    },
    {
      'id': '7',
      'titleAr': 'سيارات ومركبات',
      'titleEn': 'Automotive',
      'queryAr': 'محلات قطع غيار سيارات وورش صيانة قريبة مني',
      'queryEn': 'Auto spare parts and car repair workshop near me',
      'icon': Icons.time_to_leave_rounded,
      'color': Colors.red,
    },
    {
      'id': '8',
      'titleAr': 'هواتف ذكية وأجهزة لوحية',
      'titleEn': 'Smartphones & Mobile Devices',
      'queryAr': 'محلات صيانة هواتف ذكية وقطع غيار موبايل قريبة مني',
      'queryEn': 'Smartphone repair and mobile spare parts shop near me',
      'icon': Icons.smartphone_rounded,
      'color': Colors.teal,
    },
    {
      'id': '9',
      'titleAr': 'أخرى',
      'titleEn': 'Other',
      'queryAr': 'محلات عدد وأدوات صيانة هندسية قريبة مني',
      'queryEn': 'Engineering maintenance tools and hardware store near me',
      'icon': Icons.more_horiz_rounded,
      'color': Colors.purple,
    },
  ];

  @override
  void initState() {
    super.initState();
    if (widget.initialCategory != null && widget.initialCategory!.trim().isNotEmpty) {
      final lower = widget.initialCategory!.toLowerCase();
      final matched = _categories.firstWhere(
        (cat) =>
            lower.contains((cat['titleEn'] as String).toLowerCase()) ||
            widget.initialCategory!.contains(cat['titleAr'] as String),
        orElse: () => _categories.firstWhere((c) => c['id'] == '2'),
      );
      _selectedCategoryId = matched['id'] as String;
    }
  }

  @override
  void dispose() {
    _customQueryCtrl.dispose();
    super.dispose();
  }

  Future<void> _openLocalMaps(bool isRtl) async {
    final selectedCat = _categories.firstWhere(
      (c) => c['id'] == _selectedCategoryId,
      orElse: () => _categories.first,
    );
    final custom = _customQueryCtrl.text.trim();
    final String query = custom.isNotEmpty
        ? (isRtl ? '$custom قريبة مني' : '$custom near me')
        : (isRtl
            ? selectedCat['queryAr'] as String
            : selectedCat['queryEn'] as String);

    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': query,
    });

    try {
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isRtl
                  ? 'تعذر فتح تطبيق الخرائط على هذا الجهاز.'
                  : 'Could not open local maps app.',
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
                  ? 'تعذر فتح تطبيق الخرائط حالياً.'
                  : 'Unable to open maps app right now.',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isRtl = ref.watch(localeProvider).languageCode == 'ar';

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
                child: const Icon(Icons.map_rounded, color: _brandBlue, size: 18),
              ),
              const SizedBox(width: 8),
              Text(
                isRtl ? 'متاجر قطع الغيار والورش' : 'Parts Stores & Workshops',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: _brandBlue,
                ),
              ),
            ],
          ),
        ),
        drawer: const CustomAppDrawer(),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // بطاقة توضيحية بالهوية الزرقاء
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
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.explore_rounded,
                              color: Colors.white,
                              size: 26,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isRtl
                                      ? 'البحث المباشر عبر خرائط هاتفك'
                                      : 'Direct Search via Your Phone Maps',
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  isRtl
                                      ? 'اختر القسم أو اكتب اسم القطعة للبحث الفوري حولك في Google / Apple Maps دون تتبع GPS.'
                                      : 'Select a category or enter a part name to search nearby in Google / Apple Maps with full privacy.',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: Colors.white.withValues(alpha: 0.92),
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // حقل البحث المخصص
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            isRtl
                                ? 'ابحث باسم قطعة غيار أو ورشة محددة (اختياري)'
                                : 'Search a specific part or workshop (optional)',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1E293B),
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _customQueryCtrl,
                            style: const TextStyle(fontSize: 13, color: Color(0xFF1E293B)),
                            decoration: InputDecoration(
                              hintText: isRtl
                                  ? 'مثال: شاشة آيفون، أسلاك لف نحاس، ضاغط مكيف...'
                                  : 'e.g., iPhone screen, copper winding wire, AC compressor...',
                              hintStyle: const TextStyle(fontSize: 11.5, color: Color(0xFF94A3B8)),
                              prefixIcon: const Icon(Icons.search_rounded, color: _brandBlue, size: 20),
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
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            isRtl ? 'أو اختر التخصص الهندسي:' : 'Or choose engineering category:',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1E293B),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _categories.map((cat) {
                              final bool selected = cat['id'] == _selectedCategoryId;
                              final Color cColor = cat['color'] as Color;
                              return ChoiceChip(
                                selected: selected,
                                selectedColor: _brandBlue.withValues(alpha: 0.14),
                                backgroundColor: const Color(0xFFF8FAFC),
                                side: BorderSide(
                                  color: selected ? _brandBlue : const Color(0xFFE2E8F0),
                                ),
                                avatar: Icon(
                                  cat['icon'] as IconData,
                                  size: 16,
                                  color: selected ? _brandBlue : cColor,
                                ),
                                label: Text(
                                  isRtl ? cat['titleAr'] as String : cat['titleEn'] as String,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: selected ? FontWeight.bold : FontWeight.w600,
                                    color: selected ? _brandBlue : const Color(0xFF1E293B),
                                  ),
                                ),
                                onSelected: (_) {
                                  setState(() => _selectedCategoryId = cat['id'] as String);
                                },
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    // زر البحث البارز في الخرائط المحلية
                    SizedBox(
                      height: 52,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _brandBlue,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () => _openLocalMaps(isRtl),
                        icon: const Icon(Icons.location_on_rounded, size: 20),
                        label: Text(
                          isRtl
                              ? 'البحث في الخرائط المحلية القريبة منك'
                              : 'Search Nearby in Local Maps App',
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
