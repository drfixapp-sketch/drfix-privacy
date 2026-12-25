import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dr_fix/core/localization/app_translations.dart';
import 'package:dr_fix/main.dart';
import 'package:dr_fix/presentation/widgets/language_selector_sheet.dart';

/// Interactive, illustrated bilingual User Guide for Dr. Fix (v1.2.0).
class UserGuideScreen extends ConsumerStatefulWidget {
  const UserGuideScreen({Key? key}) : super(key: key);

  @override
  ConsumerState<UserGuideScreen> createState() => _UserGuideScreenState();
}

class _UserGuideScreenState extends ConsumerState<UserGuideScreen> {
  static const Color _brandBlue = Color(0xFF0F75BC);
  static const Color _brandBlueLight = Color(0xFF1988D8);
  static const Color _surfaceBg = Color(0xFFF8FAFC);
  static const Color _borderColor = Color(0xFFE2E8F0);
  static const Color _textDark = Color(0xFF0F172A);
  static const Color _textMuted = Color(0xFF475569);

  final Set<int> _expandedIndices = {0};

  void _toggleCard(int index) {
    setState(() {
      if (_expandedIndices.contains(index)) {
        _expandedIndices.remove(index);
      } else {
        _expandedIndices.add(index);
      }
    });
  }

  void _expandAll(int count) {
    setState(() {
      if (_expandedIndices.length == count) {
        _expandedIndices.clear();
      } else {
        _expandedIndices.addAll(List.generate(count, (i) => i));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final localeState = ref.watch(localeProvider);
    final String lang = localeState.languageCode;
    final bool isRtl = isRtlLocale(localeState);
    final String font = AppTr.fontFamilyFor(lang);
    final sections = _buildSections(lang, isRtl);
    final bool allExpanded = _expandedIndices.length == sections.length;

    return Directionality(
      textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: _surfaceBg,
        appBar: AppBar(
          elevation: 0,
          foregroundColor: Colors.white,
          flexibleSpace: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [_brandBlue, _brandBlueLight],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
          title: Text(
            AppTr.t(
              lang,
              ar: 'دليل استخدام المنصة',
              en: 'Platform User Guide',
              ur: 'پلیٹ فارم صارف گائیڈ',
              hi: 'प्लेटफॉर्म उपयोगकर्ता गाइड',
            ),
            style: TextStyle(
              fontFamily: font,
              fontWeight: FontWeight.bold,
              fontSize: 17,
              color: Colors.white,
            ),
          ),
          actions: [
            IconButton(
              tooltip: AppTr.t(lang, ar: 'تغيير اللغة', en: 'Change Language', ur: 'زبان تبدیل کریں', hi: 'भाषा बदलें'),
              icon: const Icon(Icons.translate_rounded),
              onPressed: () => showLanguageSelectorSheet(context, ref),
            ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                _buildHeroCard(lang, font, allExpanded, () => _expandAll(sections.length)),
                const SizedBox(height: 16),
                for (int i = 0; i < sections.length; i++) ...[
                  _GuideExpansionCard(
                    index: i,
                    section: sections[i],
                    isExpanded: _expandedIndices.contains(i),
                    isRtl: isRtl,
                    onTap: () => _toggleCard(i),
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeroCard(String lang, String font, bool allExpanded, VoidCallback onToggleAll) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_brandBlue, _brandBlueLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: _brandBlue.withOpacity(0.24),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.menu_book_rounded,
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
                      AppTr.t(
                        lang,
                        ar: 'دليل استخدام Dr. Fix (v1.2.0)',
                        en: 'Dr. Fix User Guide (v1.2.0)',
                        ur: 'Dr. Fix صارف گائیڈ (v1.2.0)',
                        hi: 'Dr. Fix उपयोगकर्ता गाइड (v1.2.0)',
                      ),
                      style: TextStyle(
                        fontFamily: font,
                        fontSize: 16.5,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      AppTr.t(
                        lang,
                        ar: 'شرح مصوّر خطوة بخطوة للمسارات الهندسية الخمسة',
                        en: 'Step-by-step illustrated walkthrough of the 5 tracks',
                        ur: 'پانچوں انجینئرنگ ٹریکس کی مرحلہ وار تصویری وضاحت',
                        hi: 'पांचों इंजीनियरिंग ट्रैक्स की चरण-दर-चरण सचित्र व्याख्या',
                      ),
                      style: TextStyle(
                        fontFamily: font,
                        fontSize: 12,
                        color: const Color(0xFFE0F2FE),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.16),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  AppTr.t(
                    lang,
                    ar: '6 بطاقات تفاعلية مصوّرة',
                    en: '6 Illustrated Interactive Cards',
                    ur: '6 انٹرایکٹو تصویری کارڈز',
                    hi: '6 इंटरैक्टिव सचित्र कार्ड',
                  ),
                  style: TextStyle(
                    fontFamily: font,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: onToggleAll,
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: Colors.white.withOpacity(0.18),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                icon: Icon(
                  allExpanded ? Icons.unfold_less_rounded : Icons.unfold_more_rounded,
                  size: 16,
                ),
                label: Text(
                  allExpanded
                      ? AppTr.t(lang, ar: 'طي الكل', en: 'Collapse All', ur: 'سب سمیٹیں', hi: 'सभी समेटें')
                      : AppTr.t(lang, ar: 'توسيع الكل', en: 'Expand All', ur: 'سب پھیلائیں', hi: 'सभी फैलाएं'),
                  style: TextStyle(
                    fontFamily: font,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<_GuideSection> _buildSections(String lang, bool isRtl) {
    final bool isAr = lang == 'ar';
    return [
      // 1. Quick Start & Sign In
      _GuideSection(
        number: '1',
        icon: Icons.login_rounded,
        accentColor: _brandBlue,
        title: AppTr.t(lang, ar: 'البداية السريعة والدخول', en: 'Quick Start & Sign In', ur: 'فوری آغاز اور سائن ان', hi: 'त्वरित शुरुआत और साइन इन'),
        subtitle: AppTr.t(
          lang,
          ar: 'اختيار اللغة، وضع الضيف (3 محاولات/يوم)، أو الحساب المجاني',
          en: 'Language selection, Guest Mode (3/day), or Free Account',
          ur: 'زبان کا انتخاب، مہمان موڈ (3 یومیہ)، یا مفت اکاؤنٹ',
          hi: 'भाषा चयन, अतिथि मोड (3/दिन), या निःशुल्क खाता',
        ),
        mockup: _buildQuickStartMockup(isAr),
        steps: isAr
            ? [
                'اختر لغة الواجهة المفضلة (العربية، الإنجليزية، الأردية، أو الهندية) من الشاشة الترحيبية أو القائمة الجانبية.',
                'استخدم الدخول كضيف للتجربة الفورية مع 3 محاولات تشخيص ذكي (AI) مجانية يومياً.',
                'أنشئ حساباً مجانياً (بالبريد الإلكتروني أو Google) لحفظ سجل الفحوصات ومزامنة المشاريع الهندسية.',
              ]
            : lang == 'ur'
                ? [
                    'خوش آمدید اسکرین یا سائیڈ مینو سے اپنی پسندیدہ زبان (عربی، انگریزی، اردو یا ہندی) منتخب کریں۔',
                    'روزانہ 3 مفت AI تشخیصی تجربات کے لیے مہمان موڈ استعمال کریں۔',
                    'سابقہ ریکارڈ اور انجینئرنگ پروجیکٹس محفوظ کرنے کے لیے مفت اکاؤنٹ بنائیں۔',
                  ]
                : lang == 'hi'
                    ? [
                        'स्वागत स्क्रीन या साइड मेनू से अपनी पसंदीदा भाषा (अरबी, अंग्रेजी, उर्दू या हिंदी) चुनें।',
                        'प्रतिदिन 3 निःशुल्क AI निदान परीक्षणों के लिए अतिथि मोड का उपयोग करें।',
                        'निदान इतिहास और इंजीनियरिंग प्रोजेक्ट्स सहेजने के लिए निःशुल्क खाता बनाएं।',
                      ]
                    : [
                        'Choose your preferred language (Arabic, English, Urdu, or Hindi) from the Welcome screen or side drawer.',
                        'Use Guest Mode for instant access with 3 free AI diagnostic trials per day.',
                        'Create a free account (Email or Google) to save diagnostic history and sync engineering projects.',
                      ],
      ),

      // 2. Track 1: Maintenance & Smart Diagnostics
      _GuideSection(
        number: '2',
        icon: Icons.home_repair_service_rounded,
        accentColor: _brandBlue,
        title: isRtl
            ? 'المسار 1 — الصيانة والتشخيص الذكي'
            : 'Track 1 — Smart Maintenance & Diagnostics',
        subtitle: isRtl
            ? 'تشخيص الأعطال بالصور والصوت، تقرير السلامة، PDF، والخرائط'
            : 'Text/Voice/Camera diagnosis, OSHA safety, PDF & local maps',
        mockup: _buildDiagnosticsMockup(isRtl),
        steps: isRtl
            ? [
                'اختر القسم المناسب من القطاعات التسعة (بما فيها الهواتف الذكية والأجهزة اللوحية والمعدات الصناعية).',
                'أدخل بيانات الجهاز ووصف العطل بالكتابة اليدوية، أو الإملاء الصوتي (المايكروفون)، أو التقاط حتى 3 صور بالكاميرا.',
                'اقرأ تقرير التشخيص الذكي شامل الأسباب المحتملة، تحذيرات السلامة المهنية، وخطوات الصيانة الوقائية.',
                'صدّر التقرير بصيغة PDF احترافية، أو ابحث عن متاجر قطع الغيار عبر فتح تطبيق الخرائط المحلي مباشرة.',
              ]
            : [
                'Select the target sector from the 9 sectors (including Smartphones & Tablets and Industrial Systems).',
                'Enter device details and fault description via typing, voice dictation (Mic), or up to 3 camera/gallery photos.',
                'Review the AI diagnostic report covering root causes, OSHA safety warnings, and preventive maintenance.',
                'Export a professional PDF report or search for spare parts stores directly in your local maps app.',
              ],
      ),

      // 3. Track 2: Motor Rewinding Workshop
      _GuideSection(
        number: '3',
        icon: Icons.settings_suggest_rounded,
        accentColor: const Color(0xFF0284C7),
        title: isRtl
            ? 'المسار 2 — ورشة لف المحركات'
            : 'Track 2 — Motor Rewinding Workshop',
        subtitle: isRtl
            ? 'حاسبات اللف، مخطط المجاري والتوصيل (Star/Delta)، وبطاقة PDF'
            : 'Rewinding calculators, slot/terminal diagram & PDF card',
        mockup: _buildMotorMockup(isRtl),
        steps: isRtl
            ? [
                'استخدم حاسبات خطوة اللف والمجاري، وقطر ومساحة السلك (مع خيارات التوازي)، وحاسبة التيار الاسمي.',
                'انتقل لتبويب بطاقة بيانات اللف لمعاينة مخطط توزيع المجاري وتوصيل الملفات والروزتة (Star / Delta).',
                'أضف ملاحظات الورشة ووزن النحاس ثم صدّر وشارك بطاقة المحرك كملف PDF جاهز للطباعة.',
              ]
            : [
                'Use the built-in calculators for coil pitch & slots, wire diameter/cross-section, and rated motor current.',
                'Switch to the Rewinding Data Card tab to preview the slot distribution and Star / Delta terminal diagram.',
                'Record copper weight and workshop notes, then export and share the motor card as a printable PDF.',
              ],
      ),

      // 4. Track 3: Comprehensive Engineering Design
      _GuideSection(
        number: '4',
        icon: Icons.architecture_rounded,
        accentColor: const Color(0xFF7C3AED),
        title: isRtl
            ? 'المسار 3 — التصميم الهندسي الشامل'
            : 'Track 3 — Comprehensive Engineering Design',
        subtitle: isRtl
            ? 'حاسبات الكابلات، التكييف، المضخات، الطاقة الشمسية، ومذكرة BOM'
            : 'Cables, HVAC, Pumps & Solar calculators + BOM & PDF export',
        mockup: _buildDesignMockup(isRtl),
        steps: isRtl
            ? [
                'اختر التخصص الهندسي المطلوب من قائمة التخصصات المعتمدة.',
                'استخدم الحاسبات الأربع السريعة (مقاطع الكابلات، أحمال التكييف، المضخات، والطاقة الشمسية) وأضف نتائجها إلى المذكرة.',
                'ولّد قائمة المكونات والكميات (BOM) تلقائياً وصدّر التقرير الهندسي الكامل بصيغة PDF.',
              ]
            : [
                'Select your target engineering discipline from the supported standards list.',
                'Run the 4 quick calculators (Cables, HVAC, Pumps, Solar PV) and append results directly to your design memo.',
                'Auto-generate the Bill of Materials (BOM) and export the complete engineering design report as PDF.',
              ],
      ),

      // 5. Track 4: Engineering Projects
      _GuideSection(
        number: '5',
        icon: Icons.precision_manufacturing_rounded,
        accentColor: const Color(0xFF4F46E5),
        title: isRtl
            ? 'المسار 4 — المشاريع الهندسية'
            : 'Track 4 — Engineering Projects',
        subtitle: isRtl
            ? 'تعدد المشاريع، BOQ، التكلفة والمدة، قوائم الفحص وPunch List'
            : 'Multi-project, BOQ, cost/duration, checklist & punch list',
        mockup: _buildProjectsMockup(isRtl),
        steps: isRtl
            ? [
                'اختر قطاع المشروع وأنشئ عدة مشاريع مع تفعيل الحفظ التلقائي المستمر لبياناتك.',
                'ولّد الدراسة الفنية وجدول الكميات (BOQ)، واحسب التكلفة التقديرية والمدة الزمنية بناءً على عدد العمال.',
                'وثّق قوائم الفحص الميداني بحالات (Pass / Fail / N/A) وأضف الملاحظات (Punch List) مرفقة بالصور.',
                'صدّر تقرير الاستلام والتسليم النهائي للمشروع بصيغة PDF.',
              ]
            : [
                'Choose the project sector and manage multiple projects with continuous automatic saving.',
                'Generate the technical study & Bill of Quantities (BOQ), and calculate cost & duration by worker count.',
                'Document field inspection checklists (Pass / Fail / N/A) and log Punch List items with site photos.',
                'Export the final project handover and inspection report as a PDF.',
              ],
      ),

      // 6. Track 5: Free Consultations, Encyclopedia & Community
      _GuideSection(
        number: '6',
        icon: Icons.support_agent_rounded,
        accentColor: const Color(0xFF059669),
        title: isRtl
            ? 'المسار 5 — الاستشارات، الموسوعة، والمجتمع'
            : 'Track 5 — Consultations, Encyclopedia & Community',
        subtitle: isRtl
            ? 'استشارات مجانية برقم مرجعي، التطوع، موسوعة الأعطال، والمنتدى'
            : 'Free consultations, volunteering, fault encyclopedia & forum',
        mockup: _buildCommunityMockup(isRtl),
        steps: isRtl
            ? [
                'اطلب استشارة هندسية مجانية واحصل على رقم مرجعي لمتابعة الردود من المختصين.',
                'تطوّع كمستشار خبير في تخصصك لمساعدة المهندسين والفنيين ميدانياً.',
                'تصفح موسوعة الأعطال الموثقة وابحث برمز الخطأ، مع إمكانية اقتراح أعطال وحلول جديدة.',
                'شارك تجاربك واستفساراتك في منتدى الخبراء لتبادل المعرفة العملية.',
              ]
            : [
                'Submit a free engineering consultation request and receive a reference number for tracking.',
                'Volunteer as an expert advisor in your field to support technicians and engineers.',
                'Browse the Certified Faults Encyclopedia by error code and suggest new verified faults.',
                'Engage in the Expert Forum to share field solutions and discuss complex cases.',
              ],
      ),
    ];
  }

  // ── Visual UI Mockup 1: Quick Start ───────────────────────────────────────
  Widget _buildQuickStartMockup(bool isRtl) {
    return _MockupShell(
      title: isRtl ? 'واجهة البداية والدخول' : 'Welcome & Auth Preview',
      badge: 'v1.2.0',
      child: Row(
        children: [
          Expanded(
            child: _MockupMiniBox(
              icon: Icons.translate_rounded,
              color: _brandBlue,
              label: isRtl ? 'العربية | English' : 'Arabic | English',
              sub: isRtl ? 'RTL / LTR فوري' : 'Instant RTL / LTR',
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _MockupMiniBox(
              icon: Icons.person_outline_rounded,
              color: const Color(0xFFD97706),
              label: isRtl ? 'ضيف (3 / يوم)' : 'Guest (3 / day)',
              sub: isRtl ? 'تجربة مجانية' : 'Free AI Trials',
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _MockupMiniBox(
              icon: Icons.verified_user_rounded,
              color: const Color(0xFF059669),
              label: isRtl ? 'حساب مجاني' : 'Free Account',
              sub: isRtl ? 'حفظ ومزامنة' : 'Save & Sync',
            ),
          ),
        ],
      ),
    );
  }

  // ── Visual UI Mockup 2: Diagnostics ───────────────────────────────────────
  Widget _buildDiagnosticsMockup(bool isRtl) {
    return _MockupShell(
      title: isRtl ? 'معاينة مسار التشخيص الذكي' : 'Smart Diagnostics Flow',
      badge: 'AI + PDF',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _MockupChip(icon: Icons.smartphone_rounded, label: isRtl ? 'هواتف ذكية' : 'Smartphones', selected: true),
              _MockupChip(icon: Icons.ac_unit_rounded, label: isRtl ? 'تكييف' : 'HVAC'),
              _MockupChip(icon: Icons.bolt_rounded, label: isRtl ? 'كهرباء' : 'Electrical'),
              _MockupChip(icon: Icons.precision_manufacturing_rounded, label: isRtl ? 'صناعي' : 'Industrial'),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _borderColor),
            ),
            child: Row(
              children: [
                const Icon(Icons.edit_note_rounded, size: 18, color: _brandBlue),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    isRtl ? 'وصف العطل أو رمز الخطأ...' : 'Fault description or error code...',
                    style: const TextStyle(fontFamily: 'Tajawal', fontSize: 11, color: _textMuted),
                  ),
                ),
                const Icon(Icons.mic_rounded, size: 17, color: Color(0xFF0284C7)),
                const SizedBox(width: 6),
                const Icon(Icons.camera_alt_rounded, size: 17, color: Color(0xFF059669)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _MockupActionPill(icon: Icons.health_and_safety_rounded, label: 'OSHA', color: const Color(0xFFD97706)),
              const SizedBox(width: 6),
              _MockupActionPill(icon: Icons.picture_as_pdf_rounded, label: 'PDF', color: const Color(0xFFDC2626)),
              const SizedBox(width: 6),
              _MockupActionPill(icon: Icons.map_rounded, label: isRtl ? 'خرائط محلية' : 'Local Maps', color: _brandBlue),
            ],
          ),
        ],
      ),
    );
  }

  // ── Visual UI Mockup 3: Motor Rewinding ───────────────────────────────────
  Widget _buildMotorMockup(bool isRtl) {
    return _MockupShell(
      title: isRtl ? 'معاينة ورشة لف المحركات' : 'Motor Rewinding Preview',
      badge: 'Star / Delta',
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _MockupRowLine(label: isRtl ? 'المجاري / الخطوة' : 'Slots / Pitch', value: '36 / 1-10'),
                const SizedBox(height: 5),
                _MockupRowLine(label: isRtl ? 'قطر السلك' : 'Wire Ø', value: '1.00 mm'),
                const SizedBox(height: 5),
                _MockupRowLine(label: isRtl ? 'التوصيل' : 'Connection', value: 'Delta (Δ)'),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFBAE6FD)),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: const [
                      _TerminalDot(label: 'U1'),
                      _TerminalDot(label: 'V1'),
                      _TerminalDot(label: 'W1'),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: const [
                      _TerminalDot(label: 'W2'),
                      _TerminalDot(label: 'U2'),
                      _TerminalDot(label: 'V2'),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isRtl ? 'بطاقة PDF' : 'PDF Card',
                    style: const TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0284C7),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Visual UI Mockup 4: Comprehensive Design ──────────────────────────────
  Widget _buildDesignMockup(bool isRtl) {
    return _MockupShell(
      title: isRtl ? 'الحاسبات الأربع وقائمة BOM' : '4 Calculators & BOM Memo',
      badge: 'BOM + PDF',
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: _MockupMiniBox(icon: Icons.cable_rounded, color: _brandBlue, label: isRtl ? 'كابلات' : 'Cables', sub: '+ Memo')),
              const SizedBox(width: 6),
              Expanded(child: _MockupMiniBox(icon: Icons.ac_unit_rounded, color: const Color(0xFF0284C7), label: isRtl ? 'تكييف' : 'HVAC', sub: '+ Memo')),
              const SizedBox(width: 6),
              Expanded(child: _MockupMiniBox(icon: Icons.water_drop_rounded, color: const Color(0xFF4F46E5), label: isRtl ? 'مضخات' : 'Pumps', sub: '+ Memo')),
              const SizedBox(width: 6),
              Expanded(child: _MockupMiniBox(icon: Icons.solar_power_rounded, color: const Color(0xFFD97706), label: isRtl ? 'شمسي' : 'Solar', sub: '+ Memo')),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xFFF5F3FF),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFDDD6FE)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isRtl ? 'مذكرة الحسابات + جدول BOM' : 'Design Memo + BOM Table',
                  style: const TextStyle(fontFamily: 'Tajawal', fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF6D28D9)),
                ),
                const Icon(Icons.picture_as_pdf_rounded, size: 16, color: Color(0xFF6D28D9)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Visual UI Mockup 5: Engineering Projects ──────────────────────────────
  Widget _buildProjectsMockup(bool isRtl) {
    return _MockupShell(
      title: isRtl ? 'إدارة المشاريع والفحص الميداني' : 'Projects, BOQ & Inspection',
      badge: isRtl ? 'حفظ تلقائي ✓' : 'Auto-Save ✓',
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: _MockupRowLine(label: 'BOQ', value: isRtl ? 'جداول الكميات' : 'Quantities')),
              const SizedBox(width: 8),
              Expanded(child: _MockupRowLine(label: isRtl ? 'المدة/التكلفة' : 'Cost/Days', value: isRtl ? 'حسب العمال' : 'By Workers')),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _MockupActionPill(icon: Icons.check_circle_rounded, label: 'Pass', color: const Color(0xFF059669)),
              const SizedBox(width: 6),
              _MockupActionPill(icon: Icons.cancel_rounded, label: 'Fail', color: const Color(0xFFDC2626)),
              const SizedBox(width: 6),
              _MockupActionPill(icon: Icons.remove_circle_outline_rounded, label: 'N/A', color: _textMuted),
              const Spacer(),
              _MockupActionPill(icon: Icons.add_a_photo_rounded, label: 'Punch List', color: const Color(0xFF4F46E5)),
            ],
          ),
        ],
      ),
    );
  }

  // ── Visual UI Mockup 6: Consultations & Community ─────────────────────────
  Widget _buildCommunityMockup(bool isRtl) {
    return _MockupShell(
      title: isRtl ? 'الاستشارات، الموسوعة، والمنتدى' : 'Consultations, Encyclopedia & Forum',
      badge: isRtl ? 'مجاني 100%' : '100% Free',
      child: Row(
        children: [
          Expanded(
            child: _MockupMiniBox(
              icon: Icons.confirmation_number_rounded,
              color: const Color(0xFF059669),
              label: isRtl ? 'رقم مرجعي' : 'Ref #DRF',
              sub: isRtl ? 'استشارة مجانية' : 'Free Advice',
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _MockupMiniBox(
              icon: Icons.volunteer_activism_rounded,
              color: _brandBlue,
              label: isRtl ? 'تطوّع كخبير' : 'Volunteer',
              sub: isRtl ? 'مستشار معتمد' : 'Expert Advisor',
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _MockupMiniBox(
              icon: Icons.auto_stories_rounded,
              color: const Color(0xFFD97706),
              label: isRtl ? 'الموسوعة' : 'Encyclopedia',
              sub: isRtl ? 'تصفح واقترح' : 'Browse & Add',
            ),
          ),
        ],
      ),
    );
  }
}

class _GuideSection {
  final String number;
  final IconData icon;
  final Color accentColor;
  final String title;
  final String subtitle;
  final Widget mockup;
  final List<String> steps;

  const _GuideSection({
    required this.number,
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.subtitle,
    required this.mockup,
    required this.steps,
  });
}

class _GuideExpansionCard extends StatelessWidget {
  final int index;
  final _GuideSection section;
  final bool isExpanded;
  final bool isRtl;
  final VoidCallback onTap;

  const _GuideExpansionCard({
    required this.index,
    required this.section,
    required this.isExpanded,
    required this.isRtl,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isExpanded
              ? section.accentColor.withOpacity(0.45)
              : const Color(0xFFE2E8F0),
          width: isExpanded ? 1.4 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isExpanded ? 0.06 : 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: section.accentColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(section.icon, color: section.accentColor, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          section.title,
                          style: const TextStyle(
                            fontFamily: 'Tajawal',
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          section.subtitle,
                          style: const TextStyle(
                            fontFamily: 'Tajawal',
                            fontSize: 11.5,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  AnimatedRotation(
                    turns: isExpanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: section.accentColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeInOut,
            child: isExpanded
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Divider(color: Color(0xFFE2E8F0), height: 1),
                        const SizedBox(height: 12),
                        section.mockup,
                        const SizedBox(height: 14),
                        for (int i = 0; i < section.steps.length; i++) ...[
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 22,
                                height: 22,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: section.accentColor,
                                  shape: BoxShape.circle,
                                ),
                                child: Text(
                                  '${i + 1}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  section.steps[i],
                                  style: const TextStyle(
                                    fontFamily: 'Tajawal',
                                    fontSize: 12.8,
                                    height: 1.5,
                                    color: Color(0xFF334155),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (i < section.steps.length - 1)
                            const SizedBox(height: 9),
                        ],
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _MockupShell extends StatelessWidget {
  final String title;
  final String badge;
  final Widget child;

  const _MockupShell({
    required this.title,
    required this.badge,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFCBD5E1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF475569),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F75BC).withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  badge,
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F75BC),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _MockupMiniBox extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String sub;

  const _MockupMiniBox({
    required this.icon,
    required this.color,
    required this.label,
    required this.sub,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F172A),
            ),
          ),
          Text(
            sub,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 9.5,
              color: Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }
}

class _MockupChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;

  const _MockupChip({
    required this.icon,
    required this.label,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: selected ? const Color(0xFF0F75BC) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: selected ? const Color(0xFF0F75BC) : const Color(0xFFCBD5E1),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 13,
            color: selected ? Colors.white : const Color(0xFF475569),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
              color: selected ? Colors.white : const Color(0xFF334155),
            ),
          ),
        ],
      ),
    );
  }
}

class _MockupActionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _MockupActionPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _MockupRowLine extends StatelessWidget {
  final String label;
  final String value;

  const _MockupRowLine({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 10,
              color: Color(0xFF64748B),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F172A),
            ),
          ),
        ],
      ),
    );
  }
}

class _TerminalDot extends StatelessWidget {
  final String label;
  const _TerminalDot({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFF0F75BC).withOpacity(0.12),
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFF0F75BC)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 8.5,
          fontWeight: FontWeight.bold,
          color: Color(0xFF0F75BC),
        ),
      ),
    );
  }
}
