import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Rect;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'package:dr_fix/core/localization/app_translations.dart';
import '../models/design_disciplines_config.dart';
import '../models/diagnostic_report_model.dart';
import '../models/engineering_design_model.dart';
import '../models/engineering_project_model.dart';
import '../models/verified_fault_model.dart';
import '../../presentation/widgets/contextual_diagnostic_chat_sheet.dart';
import '../../presentation/widgets/forum_models_and_providers.dart';

/// خدمة توليد ومشاركة ملخص تقرير التشخيص الكامل بصيغة PDF
class PdfExportService {
  static const _brandBlue = PdfColor.fromInt(0xFF0F75BC);
  static const _darkText = PdfColor.fromInt(0xFF1E293B);
  static const _mutedText = PdfColor.fromInt(0xFF64748B);
  static const _cardBg = PdfColor.fromInt(0xFFF8FAFC);
  static const _borderColor = PdfColor.fromInt(0xFFE2E8F0);
  static const _dangerBg = PdfColor.fromInt(0xFFFEF2F2);
  static const _dangerText = PdfColor.fromInt(0xFF991B1B);
  static const _phaseRed = PdfColor.fromInt(0xFFDC2626);
  static const _phaseGreen = PdfColor.fromInt(0xFF059669);

  /// ينظف النصوص من الإيموجي والرموز غير المدعومة في خط Tajawal لتفادي خطأ missing glyph.
  static String _sanitizePdfText(String text) {
    if (text.isEmpty) return '';
    String cleaned = text
        .replaceAll('Ω', 'Ohm')
        .replaceAll('Δ', 'Delta')
        .replaceAll('ϕ', 'phi')
        .replaceAll('φ', 'phi')
        .replaceAll('Φ', 'phi')
        .replaceAll('²', '2')
        .replaceAll('³', '3')
        .replaceAll('×', 'x')
        .replaceAll('→', '->')
        .replaceAll('←', '<-')
        .replaceAll('—', '-')
        .replaceAll('–', '-')
        .replaceAll('•', '-')
        .replaceAll('°', ' deg')
        .replaceAll('μ', 'u')
        .replaceAll('µ', 'u')
        .replaceAll('η', 'eta')
        .replaceAll('√', 'sqrt');

    // الإبقاء فقط على الأحرف الإنجليزية واللاتينية القياسية، الأرقام، علامات الترقيم، العربية/الأردية، والهندية (Devanagari)
    cleaned = cleaned.replaceAll(
      RegExp(r'[^\x09\x0A\x0D\x20-\x7E\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF\u0900-\u097F\uFB50-\uFDFF\uFE70-\uFEFF]'),
      '',
    );
    return cleaned.replaceAll(RegExp(r' {2,}'), ' ').trim();
  }

  static Future<({pw.Font regular, pw.Font bold})> _loadPdfFonts({
    required bool isRtl,
    String? langCode,
  }) async {
    final code = langCode ?? (isRtl ? 'ar' : 'en');
    String regularPath = 'assets/fonts/Tajawal-Regular.ttf';
    String boldPath = 'assets/fonts/Tajawal-Bold.ttf';

    if (code == 'ur') {
      regularPath = 'assets/fonts/NotoNaskhArabic-Regular.ttf';
      boldPath = 'assets/fonts/NotoNaskhArabic-Bold.ttf';
    } else if (code == 'hi') {
      regularPath = 'assets/fonts/NotoSansDevanagari-Regular.ttf';
      boldPath = 'assets/fonts/NotoSansDevanagari-Bold.ttf';
    }

    final regularData = await rootBundle.load(regularPath);
    final boldData = await rootBundle.load(boldPath);
    return (regular: pw.Font.ttf(regularData), bold: pw.Font.ttf(boldData));
  }

  static pw.TextDirection _pdfDirection({required bool isRtl, String? langCode}) {
    final code = langCode ?? (isRtl ? 'ar' : 'en');
    return isRtlCode(code) ? pw.TextDirection.rtl : pw.TextDirection.ltr;
  }

  static String _cleanMarkdownForPdf(String text) {
    final noMd = text
        .replaceAll('```', '')
        .replaceAll(RegExp(r'^#{1,6}\s*', multiLine: true), '')
        .replaceAll('**', '')
        .replaceAll('__', '')
        .replaceAll(RegExp(r'^\*\s+', multiLine: true), '- ')
        .replaceAll('`', '');
    return _sanitizePdfText(noMd);
  }

  /// يولّد ملف PDF منسقاً باللغة المختارة (RTL للعربية/الأردية / LTR للإنجليزية/الهندية) ويفتحه للمشاركة الفورية.
  static Future<void> exportAndShareReport({
    required DiagnosticReportModel report,
    List<DiagnosticChatMessage> chatHistory = const [],
    required bool isRtl,
    String? langCode,
    Rect? sharePositionOrigin,
  }) async {
    final fonts = await _loadPdfFonts(isRtl: isRtl, langCode: langCode);
    final regularFont = fonts.regular;
    final boldFont = fonts.bold;

    final pdf = pw.Document();
    final now = DateTime.now();
    final dateStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} '
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    final textDirection = _pdfDirection(isRtl: isRtl, langCode: langCode);

    pdf.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(28),
          textDirection: textDirection,
          theme: pw.ThemeData.withFont(
            base: regularFont,
            bold: boldFont,
          ),
        ),
        header: (context) => _buildHeader(isRtl: isRtl, dateStr: dateStr),
        footer: (context) => _buildFooter(context: context, isRtl: isRtl, langCode: langCode),
        build: (context) => [
          pw.SizedBox(height: 12),
          if (_hasUserDeviceInfo(report)) ...[
            _buildUserDeviceInfoSection(report: report, isRtl: isRtl),
            pw.SizedBox(height: 14),
          ],
          _buildPrimarySection(report: report, isRtl: isRtl),
          if (report.differentialDiagnoses.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            _buildDifferentialSection(report: report, isRtl: isRtl),
          ],
          if (report.actionableSteps.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            _buildStepsSection(report: report, isRtl: isRtl),
          ],
          if (report.oshaSafetyAlerts.isNotEmpty || report.dynamicRiskQuestions.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            _buildSafetySection(report: report, isRtl: isRtl),
          ],
          if (_hasPreventiveMaintenance(report)) ...[
            pw.SizedBox(height: 14),
            _buildPreventiveMaintenanceSection(report: report, isRtl: isRtl),
          ],
        ],
      ),
    );

    final pdfBytes = await pdf.save();

    final shareSubject = isRtl
        ? 'تقرير التشخيص الهندسي - Dr. Fix'
        : 'Dr. Fix Diagnostic Report';
    final shareText = isRtl
        ? 'ملخص تقرير التشخيص الهندسي: ${report.primaryDiagnosis.faultName}'
        : 'Engineering Diagnostic Report Summary: ${report.primaryDiagnosis.faultName}';

    if (kIsWeb) {
      await Share.shareXFiles(
        [
          XFile.fromData(
            pdfBytes,
            mimeType: 'application/pdf',
            name: 'DrFix_Diagnostic_Report.pdf',
          ),
        ],
        subject: shareSubject,
        text: shareText,
        sharePositionOrigin: sharePositionOrigin,
      );
      return;
    }

    final tempDir = await getTemporaryDirectory();
    final file = File('${tempDir.path}/DrFix_Diagnostic_Report.pdf');
    await file.writeAsBytes(pdfBytes);

    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/pdf')],
      subject: shareSubject,
      text: shareText,
      sharePositionOrigin: sharePositionOrigin,
    );
  }

  static pw.Widget _buildHeader({required bool isRtl, required String dateStr}) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 10),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: _brandBlue, width: 2),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'Dr. Fix',
                style: const pw.TextStyle(
                  fontSize: 20,
                  fontWeight: pw.FontWeight.bold,
                  color: _brandBlue,
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                _sanitizePdfText(
                  isRtl
                      ? 'تقرير التشخيص الهندسي الذكي'
                      : 'Smart Engineering Diagnostic Report',
                ),
                style: const pw.TextStyle(fontSize: 11, color: _mutedText),
              ),
            ],
          ),
          pw.Text(
            _sanitizePdfText(isRtl ? 'التاريخ: $dateStr' : 'Date: $dateStr'),
            style: const pw.TextStyle(fontSize: 10, color: _mutedText),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildFooter({
    required pw.Context context,
    required bool isRtl,
    String? langCode,
  }) {
    final code = langCode ?? (isRtl ? 'ar' : 'en');
    final promoText = AppTr.t(
      code,
      ar: 'تم إنشاء هذا التقرير مجاناً عبر منصة Dr. Fix — https://drfix-app.com',
      en: 'Generated for free via Dr. Fix Platform — https://drfix-app.com',
      ur: 'یہ رپورٹ Dr. Fix پلیٹ فارم کے ذریعے مفت تیار کی گئی — https://drfix-app.com',
      hi: 'यह रिपोर्ट Dr. Fix प्लेटफॉर्म द्वारा निःशुल्क बनाई गई — https://drfix-app.com',
    );
    final pageText = AppTr.t(
      code,
      ar: 'صفحة ${context.pageNumber} من ${context.pagesCount}',
      en: 'Page ${context.pageNumber} of ${context.pagesCount}',
      ur: 'صفحہ ${context.pageNumber} از ${context.pagesCount}',
      hi: 'पृष्ठ ${context.pageNumber} / ${context.pagesCount}',
    );
    return pw.Container(
      padding: const pw.EdgeInsets.only(top: 8),
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: _borderColor, width: 0.8)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Expanded(
            child: pw.Text(
              _sanitizePdfText(promoText),
              style: const pw.TextStyle(fontSize: 8.5, color: _mutedText),
            ),
          ),
          pw.SizedBox(width: 8),
          pw.Text(
            _sanitizePdfText(pageText),
            style: const pw.TextStyle(fontSize: 8.5, color: _mutedText),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildSectionTitle(String title) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 6),
      child: pw.Text(
        _sanitizePdfText(title),
        style: const pw.TextStyle(
          fontSize: 13,
          fontWeight: pw.FontWeight.bold,
          color: _brandBlue,
        ),
      ),
    );
  }

  static bool _hasUserDeviceInfo(DiagnosticReportModel report) {
    return (report.categoryName?.trim().isNotEmpty ?? false) ||
        (report.deviceName?.trim().isNotEmpty ?? false) ||
        (report.deviceModel?.trim().isNotEmpty ?? false) ||
        (report.userProblemDescription?.trim().isNotEmpty ?? false);
  }

  static pw.Widget _buildUserDeviceInfoSection({
    required DiagnosticReportModel report,
    required bool isRtl,
  }) {
    final rows = <MapEntry<String, String>>[
      if (report.categoryName?.trim().isNotEmpty ?? false)
        MapEntry(isRtl ? 'القسم الهندسي' : 'Category', report.categoryName!.trim()),
      if (report.deviceName?.trim().isNotEmpty ?? false)
        MapEntry(isRtl ? 'اسم / نوع الجهاز' : 'Device Name / Type', report.deviceName!.trim()),
      if (report.deviceModel?.trim().isNotEmpty ?? false)
        MapEntry(isRtl ? 'الماركة والموديل' : 'Brand & Model', report.deviceModel!.trim()),
      if (report.userProblemDescription?.trim().isNotEmpty ?? false)
        MapEntry(isRtl ? 'وصف المشكلة المدخل' : 'Reported Problem', report.userProblemDescription!.trim()),
    ];

    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: _cardBg,
        borderRadius: pw.BorderRadius.circular(8),
        border: pw.Border.all(color: _brandBlue, width: 1),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          _buildSectionTitle(
            isRtl ? 'بيانات الجهاز ووصف المشكلة' : 'Device & Problem Details',
          ),
          ...rows.map(
            (e) => pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 4),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.SizedBox(
                    width: 115,
                    child: pw.Text(
                      _sanitizePdfText('${e.key}:'),
                      style: const pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                        color: _mutedText,
                      ),
                    ),
                  ),
                  pw.Expanded(
                    child: pw.Text(
                      _sanitizePdfText(e.value),
                      style: const pw.TextStyle(
                        fontSize: 10,
                        color: _darkText,
                        lineSpacing: 2.0,
                      ),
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

  static pw.Widget _buildPrimarySection({
    required DiagnosticReportModel report,
    required bool isRtl,
  }) {
    final primary = report.primaryDiagnosis;
    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: _cardBg,
        borderRadius: pw.BorderRadius.circular(8),
        border: pw.Border.all(color: _borderColor, width: 1),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          _buildSectionTitle(
            isRtl ? 'التشخيص الرئيسي ووصف المشكلة' : 'Primary Diagnosis & Problem Summary',
          ),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Expanded(
                child: pw.Text(
                  _sanitizePdfText(primary.faultName),
                  style: const pw.TextStyle(
                    fontSize: 13,
                    fontWeight: pw.FontWeight.bold,
                    color: _darkText,
                  ),
                ),
              ),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: pw.BoxDecoration(
                  color: _brandBlue,
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Text(
                  isRtl
                      ? 'الثقة: ${primary.confidenceScore}%'
                      : 'Confidence: ${primary.confidenceScore}%',
                  style: const pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.white,
                  ),
                ),
              ),
            ],
          ),
          if (primary.mechanicalExplanation.trim().isNotEmpty) ...[
            pw.SizedBox(height: 6),
            pw.Text(
              _sanitizePdfText(primary.mechanicalExplanation),
              style: const pw.TextStyle(fontSize: 10.5, color: _darkText, lineSpacing: 3),
            ),
          ],
        ],
      ),
    );
  }

  static pw.Widget _buildDifferentialSection({
    required DiagnosticReportModel report,
    required bool isRtl,
  }) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        _buildSectionTitle(
          isRtl ? 'الأسباب المحتملة' : 'Possible Causes',
        ),
        ...report.differentialDiagnoses.map(
          (item) => pw.Container(
            margin: const pw.EdgeInsets.only(bottom: 5),
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: _borderColor, width: 0.8),
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Expanded(
                  child: pw.Text(
                    _sanitizePdfText(item.faultName),
                    style: const pw.TextStyle(fontSize: 10.5, color: _darkText),
                  ),
                ),
                pw.SizedBox(width: 8),
                pw.Text(
                  '${item.probability}%',
                  style: const pw.TextStyle(
                    fontSize: 10.5,
                    fontWeight: pw.FontWeight.bold,
                    color: _brandBlue,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  static pw.Widget _buildStepsSection({
    required DiagnosticReportModel report,
    required bool isRtl,
  }) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        _buildSectionTitle(
          isRtl ? 'خطوات الفحص والحل' : 'Inspection & Actionable Steps',
        ),
        ...report.actionableSteps.asMap().entries.map(
          (entry) => pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 5),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  '${entry.key + 1}. ',
                  style: const pw.TextStyle(
                    fontSize: 10.5,
                    fontWeight: pw.FontWeight.bold,
                    color: _brandBlue,
                  ),
                ),
                pw.Expanded(
                  child: pw.Text(
                    _sanitizePdfText(entry.value),
                    style: const pw.TextStyle(
                      fontSize: 10.5,
                      color: _darkText,
                      lineSpacing: 2.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  static pw.Widget _buildSafetySection({
    required DiagnosticReportModel report,
    required bool isRtl,
  }) {
    final allSafetyItems = <String>[
      ...report.oshaSafetyAlerts,
      ...report.dynamicRiskQuestions,
    ].where((s) => s.trim().isNotEmpty).toList();

    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: _dangerBg,
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: _dangerText, width: 0.8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Text(
            _sanitizePdfText(
              isRtl
                  ? 'تقييم السلامة قبل البدء والمخاطر (Safety Assessment)'
                  : 'Pre-Start Safety Assessment & Hazards (OSHA)',
            ),
            style: const pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: _dangerText,
            ),
          ),
          pw.SizedBox(height: 5),
          ...allSafetyItems.map(
            (alert) => pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 3),
              child: pw.Text(
                _sanitizePdfText('- $alert'),
                style: const pw.TextStyle(fontSize: 10, color: _dangerText),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static bool _hasPreventiveMaintenance(DiagnosticReportModel report) {
    return report.longevityRecommendations.isNotEmpty ||
        report.operatingErrors.isNotEmpty ||
        report.maintenanceDaily.isNotEmpty ||
        report.maintenanceWeekly.isNotEmpty ||
        report.maintenanceMonthly.isNotEmpty;
  }

  static pw.Widget _buildPreventiveMaintenanceSection({
    required DiagnosticReportModel report,
    required bool isRtl,
  }) {
    pw.Widget buildSubList(String heading, List<String> items) {
      if (items.isEmpty) return pw.SizedBox();
      return pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 6),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Text(
              _sanitizePdfText(heading),
              style: const pw.TextStyle(
                fontSize: 10.5,
                fontWeight: pw.FontWeight.bold,
                color: _brandBlue,
              ),
            ),
            pw.SizedBox(height: 2),
            ...items.map(
              (item) => pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 2),
                child: pw.Text(
                  _sanitizePdfText('- $item'),
                  style: const pw.TextStyle(fontSize: 9.5, color: _darkText),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: _cardBg,
        borderRadius: pw.BorderRadius.circular(8),
        border: pw.Border.all(color: _borderColor, width: 1),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          _buildSectionTitle(
            isRtl
                ? 'الصيانة الوقائية وكيف تحافظ على المعدة (Preventive Maintenance)'
                : 'Preventive Maintenance & Equipment Care',
          ),
          buildSubList(
            isRtl ? 'توصيات الحفاظ على المعدة وإطالة عمرها:' : 'Longevity Recommendations:',
            report.longevityRecommendations,
          ),
          buildSubList(
            isRtl ? 'أخطاء تشغيلية يجب تفاديها:' : 'Operating Errors to Avoid:',
            report.operatingErrors,
          ),
          buildSubList(
            isRtl ? 'الفحص اليومي:' : 'Daily Checks:',
            report.maintenanceDaily,
          ),
          buildSubList(
            isRtl ? 'الفحص الأسبوعي:' : 'Weekly Checks:',
            report.maintenanceWeekly,
          ),
          buildSubList(
            isRtl ? 'الفحص الشهري:' : 'Monthly Checks:',
            report.maintenanceMonthly,
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildChatSection({
    required List<DiagnosticChatMessage> chatHistory,
    required bool isRtl,
  }) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        _buildSectionTitle(
          isRtl
              ? 'سجل الاستفسارات والمحادثة مع المساعد الذكي'
              : 'AI Follow-up Chat Log',
        ),
        ...chatHistory.map((msg) {
          final senderLabel = msg.isUser
              ? (isRtl ? 'الفني' : 'Technician')
              : (isRtl ? 'المساعد الذكي (Dr. Fix)' : 'AI Assistant (Dr. Fix)');
          return pw.Container(
            margin: const pw.EdgeInsets.only(bottom: 6),
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              color: _cardBg,
              borderRadius: pw.BorderRadius.circular(6),
              border: pw.Border.all(color: _borderColor, width: 0.8),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Text(
                  senderLabel,
                  style: const pw.TextStyle(
                    fontSize: 9.5,
                    fontWeight: pw.FontWeight.bold,
                    color: _brandBlue,
                  ),
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  _sanitizePdfText(msg.text),
                  style: const pw.TextStyle(
                    fontSize: 10,
                    color: _darkText,
                    lineSpacing: 2.5,
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  /// يولّد بطاقة بيانات لف محرك كهربائي بصيغة PDF ثنائية/رباعية اللغة ويشاركها عبر الموبايل والويب.
  static Future<void> exportAndShareMotorRewindingCard({
    required bool isRtl,
    String? langCode,
    required String power,
    required String voltage,
    required String frequency,
    required String rpm,
    required String connectionType,
    String groupConnection = 'Series',
    required String slotsCount,
    required String coilPitch,
    required String turnsCount,
    required String wireGauge,
    required String copperWeight,
    String notes = '',
    Rect? sharePositionOrigin,
  }) async {
    final fonts = await _loadPdfFonts(isRtl: isRtl, langCode: langCode);
    final regularFont = fonts.regular;
    final boldFont = fonts.bold;

    final pdf = pw.Document();
    final now = DateTime.now();
    final dateStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} '
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    final textDirection = _pdfDirection(isRtl: isRtl, langCode: langCode);

    String val(String input) {
      final s = _sanitizePdfText(input);
      return s.isEmpty ? '-' : s;
    }

    final int parsedSlots = (int.tryParse(slotsCount.trim()) ?? 24).clamp(6, 36);
    final int parsedPitchSpan = _parsePitchSpan(coilPitch, parsedSlots);

    final rows = <MapEntry<String, String>>[
      MapEntry(isRtl ? 'القدرة (kW / HP)' : 'Power (kW / HP)', val(power)),
      MapEntry(isRtl ? 'الجهد (Volt)' : 'Voltage (V)', val(voltage)),
      MapEntry(isRtl ? 'التردد (Hz)' : 'Frequency (Hz)', val(frequency)),
      MapEntry(isRtl ? 'السرعة (RPM)' : 'Speed (RPM)', val(rpm)),
      MapEntry(isRtl ? 'توصيلة الروزتة' : 'Terminal Connection', val(connectionType)),
      MapEntry(isRtl ? 'توصيل المجموعات' : 'Group Connection', val(groupConnection)),
      MapEntry(isRtl ? 'عدد المجاري (Slots)' : 'Slots Count', val(slotsCount)),
      MapEntry(isRtl ? 'خطوة اللف (Pitch)' : 'Coil Pitch', val(coilPitch)),
      MapEntry(isRtl ? 'عدد اللفات (Turns)' : 'Turns per Coil', val(turnsCount)),
      MapEntry(isRtl ? 'قطر السلك (mm)' : 'Wire Diameter (mm)', val(wireGauge)),
      MapEntry(isRtl ? 'وزن النحاس (kg)' : 'Copper Weight (kg)', val(copperWeight)),
    ];

    pdf.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(28),
          textDirection: textDirection,
          theme: pw.ThemeData.withFont(
            base: regularFont,
            bold: boldFont,
          ),
        ),
        header: (context) => _buildHeader(isRtl: isRtl, dateStr: dateStr),
        footer: (context) => _buildFooter(context: context, isRtl: isRtl, langCode: langCode),
        build: (context) => [
          pw.SizedBox(height: 12),
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: _cardBg,
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: _brandBlue, width: 1.2),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Text(
                  _sanitizePdfText(
                    isRtl
                        ? 'بطاقة بيانات لف المحرك الكهربائي'
                        : 'Electric Motor Rewinding Data Card',
                  ),
                  style: const pw.TextStyle(
                    fontSize: 15,
                    fontWeight: pw.FontWeight.bold,
                    color: _brandBlue,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  _sanitizePdfText(
                    isRtl
                        ? 'وثيقة فنية صادرة عن ورشة لف المحركات - Dr. Fix'
                        : 'Technical Specification Sheet - Dr. Fix Motor Workshop',
                  ),
                  style: const pw.TextStyle(fontSize: 10, color: _mutedText),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 14),
          _buildSectionTitle(
            isRtl ? 'المواصفات الفنية وبيانات اللف' : 'Technical & Winding Specifications',
          ),
          pw.Table(
            border: pw.TableBorder.all(color: _borderColor, width: 0.8),
            columnWidths: {
              0: const pw.FlexColumnWidth(1.2),
              1: const pw.FlexColumnWidth(1.5),
            },
            children: rows.map((entry) {
              return pw.TableRow(
                children: [
                  pw.Container(
                    color: _cardBg,
                    padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    child: pw.Text(
                      _sanitizePdfText(entry.key),
                      style: const pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                        color: _darkText,
                      ),
                    ),
                  ),
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    child: pw.Text(
                      _sanitizePdfText(entry.value),
                      style: const pw.TextStyle(
                        fontSize: 10,
                        color: _darkText,
                      ),
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
          pw.SizedBox(height: 14),
          _buildSectionTitle(
            isRtl
                ? 'مخطط لف المجاري والتوصيل والروزتة'
                : 'Winding Slot, Connection & Terminal Diagram',
          ),
          _buildPdfWindingDiagramSection(
            isRtl: isRtl,
            slots: parsedSlots,
            pitchSpan: parsedPitchSpan,
            connectionType: connectionType,
            groupConnection: groupConnection,
          ),
          if (_sanitizePdfText(notes).isNotEmpty) ...[
            pw.SizedBox(height: 14),
            _buildSectionTitle(
              isRtl ? 'ملاحظات الورشة والفحص' : 'Workshop & Inspection Notes',
            ),
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: _cardBg,
                borderRadius: pw.BorderRadius.circular(6),
                border: pw.Border.all(color: _borderColor, width: 0.8),
              ),
              child: pw.Text(
                _sanitizePdfText(notes),
                style: const pw.TextStyle(
                  fontSize: 10.5,
                  color: _darkText,
                  lineSpacing: 2.5,
                ),
              ),
            ),
          ],
        ],
      ),
    );

    final pdfBytes = await pdf.save();
    final shareSubject = _sanitizePdfText(
      isRtl
          ? 'بطاقة بيانات لف المحرك - Dr. Fix'
          : 'Dr. Fix Motor Rewinding Card',
    );
    final shareText = _sanitizePdfText(
      isRtl
          ? 'بطاقة بيانات لف المحرك الكهربائي (${val(power)} - ${val(connectionType)})'
          : 'Electric Motor Rewinding Card (${val(power)} - ${val(connectionType)})',
    );

    if (kIsWeb) {
      await Share.shareXFiles(
        [
          XFile.fromData(
            pdfBytes,
            mimeType: 'application/pdf',
            name: 'DrFix_Motor_Rewinding_Card.pdf',
          ),
        ],
        subject: shareSubject,
        text: shareText,
        sharePositionOrigin: sharePositionOrigin,
      );
      return;
    }

    final tempDir = await getTemporaryDirectory();
    final file = File('${tempDir.path}/DrFix_Motor_Rewinding_Card.pdf');
    await file.writeAsBytes(pdfBytes);

    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/pdf')],
      subject: shareSubject,
      text: shareText,
      sharePositionOrigin: sharePositionOrigin,
    );
  }

  static int _parsePitchSpan(String pitchText, int slots) {
    final nums = RegExp(r'\d+')
        .allMatches(pitchText)
        .map((m) => int.tryParse(m.group(0) ?? ''))
        .whereType<int>()
        .toList();
    if (nums.length >= 2) {
      return (nums[1] - nums[0]).abs().clamp(2, slots ~/ 2);
    }
    if (nums.length == 1) {
      return nums[0].clamp(2, slots ~/ 2);
    }
    return (slots ~/ 4).clamp(2, 12);
  }

  static pw.Widget _buildPdfWindingDiagramSection({
    required bool isRtl,
    required int slots,
    required int pitchSpan,
    required String connectionType,
    required String groupConnection,
  }) {
    final bool isStar = connectionType.toLowerCase().contains('star') &&
        !connectionType.toLowerCase().contains('delta');
    final bool isDelta = connectionType.toLowerCase().contains('delta');

    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(8),
        border: pw.Border.all(color: _borderColor, width: 0.9),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                _sanitizePdfText(
                  isRtl
                      ? 'المجاري: $slots | الخطوة: $pitchSpan | المجموعات: $groupConnection'
                      : 'Slots: $slots | Pitch: $pitchSpan | Groups: $groupConnection',
                ),
                style: const pw.TextStyle(
                  fontSize: 9.5,
                  fontWeight: pw.FontWeight.bold,
                  color: _darkText,
                ),
              ),
              pw.Text(
                'U (Red)  |  V (Blue)  |  W (Green)',
                style: const pw.TextStyle(fontSize: 8.5, color: _mutedText),
              ),
            ],
          ),
          pw.SizedBox(height: 6),
          pw.Directionality(
            textDirection: pw.TextDirection.ltr,
            child: pw.CustomPaint(
              size: const PdfPoint(500, 95),
              painter: (PdfGraphics canvas, PdfPoint size) {
                final double marginX = 12;
                final double usableW = size.x - marginX * 2;
                final double step = usableW / slots;
                final double slotY = 42;

                // رسم أقواس خطوة اللف وتلوين الأطوار الثلاثة (U=أحمر، V=أزرق، W=أخضر)
                for (int i = 0; i < slots; i++) {
                  final int endIdx = i + pitchSpan;
                  if (endIdx >= slots) continue;
                  final int phase = (i ~/ 2) % 3;
                  final PdfColor phaseColor = phase == 0
                      ? _phaseRed
                      : (phase == 1 ? _brandBlue : _phaseGreen);
                  final double x1 = marginX + (i + 0.5) * step;
                  final double x2 = marginX + (endIdx + 0.5) * step;
                  final double midX = (x1 + x2) / 2;
                  final double arcHeight = 22 + (phase * 7);

                  canvas
                    ..setStrokeColor(phaseColor)
                    ..setLineWidth(1.1)
                    ..moveTo(x1, slotY + 10)
                    ..curveTo(
                      x1,
                      slotY + 10 + arcHeight,
                      x2,
                      slotY + 10 + arcHeight,
                      x2,
                      slotY + 10,
                    )
                    ..strokePath();

                  // خط توصيل المجموعات السفلي (نهاية بنهاية)
                  if (i + 1 < slots && (i % 4 == 1)) {
                    final double gx2 = marginX + ((i + 3).clamp(0, slots - 1) + 0.5) * step;
                    canvas
                      ..setStrokeColor(phaseColor)
                      ..setLineWidth(0.9)
                      ..moveTo(midX - step * 0.5, slotY - 4)
                      ..lineTo(midX - step * 0.5, slotY - 14)
                      ..lineTo(gx2, slotY - 14)
                      ..lineTo(gx2, slotY - 4)
                      ..strokePath();
                  }
                }

                // رسم صف المجاري
                for (int i = 0; i < slots; i++) {
                  final int phase = (i ~/ 2) % 3;
                  final PdfColor phaseColor = phase == 0
                      ? _phaseRed
                      : (phase == 1 ? _brandBlue : _phaseGreen);
                  final double x = marginX + i * step + 1.5;
                  final double w = (step - 3).clamp(4.0, 14.0);
                  canvas
                    ..setFillColor(phaseColor)
                    ..drawRect(x, slotY - 4, w, 14)
                    ..fillPath();
                }
              },
            ),
          ),
          pw.Directionality(
            textDirection: pw.TextDirection.ltr,
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('1', style: const pw.TextStyle(fontSize: 8, color: _mutedText)),
                pw.Text('U1-U2  |  V1-V2  |  W1-W2',
                    style: const pw.TextStyle(
                        fontSize: 8.5,
                        fontWeight: pw.FontWeight.bold,
                        color: _darkText)),
                pw.Text('$slots',
                    style: const pw.TextStyle(fontSize: 8, color: _mutedText)),
              ],
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Divider(color: _borderColor, height: 1),
          pw.SizedBox(height: 8),
          pw.Row(
            children: [
              pw.Expanded(
                child: pw.Text(
                  _sanitizePdfText(
                    isRtl
                        ? 'مخطط الروزتة النهائي: ${_sanitizePdfText(connectionType)}'
                        : 'Terminal Box: ${_sanitizePdfText(connectionType)}',
                  ),
                  style: const pw.TextStyle(
                    fontSize: 9.5,
                    fontWeight: pw.FontWeight.bold,
                    color: _brandBlue,
                  ),
                ),
              ),
              pw.Directionality(
                textDirection: pw.TextDirection.ltr,
                child: pw.Column(
                  children: [
                    pw.Text('W2    U2    V2',
                        style: const pw.TextStyle(
                            fontSize: 8,
                            fontWeight: pw.FontWeight.bold,
                            color: _darkText)),
                    pw.CustomPaint(
                      size: const PdfPoint(110, 36),
                      painter: (PdfGraphics canvas, PdfPoint size) {
                        final xs = [20.0, 55.0, 90.0];
                        final topY = 28.0;
                        final botY = 8.0;

                        if (isStar) {
                          // قصر النجمة على الصف العلوي W2 - U2 - V2
                          canvas
                            ..setStrokeColor(_brandBlue)
                            ..setLineWidth(3.0)
                            ..moveTo(xs[0], topY)
                            ..lineTo(xs[2], topY)
                            ..strokePath();
                        } else if (isDelta) {
                          // جسور الدلتا الرأسية
                          canvas
                            ..setStrokeColor(_brandBlue)
                            ..setLineWidth(3.0);
                          for (final x in xs) {
                            canvas
                              ..moveTo(x, topY)
                              ..lineTo(x, botY)
                              ..strokePath();
                          }
                        }

                        for (final x in xs) {
                          for (final y in [topY, botY]) {
                            canvas
                              ..setFillColor(_darkText)
                              ..drawEllipse(x, y, 4, 4)
                              ..fillPath();
                          }
                        }
                      },
                    ),
                    pw.Text('U1    V1    W1',
                        style: const pw.TextStyle(
                            fontSize: 8,
                            fontWeight: pw.FontWeight.bold,
                            color: _darkText)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// يولّد التقرير الهندسي الشامل للمشروع بصيغة PDF مع الصور وخانات التوقيع.
  static Future<void> exportAndShareEngineeringProjectReport(
    EngineeringProjectModel project,
    bool isRtl, {
    String? langCode,
    Rect? sharePositionOrigin,
  }) async {
    final fonts = await _loadPdfFonts(isRtl: isRtl, langCode: langCode);
    final regularFont = fonts.regular;
    final boldFont = fonts.bold;

    final pdf = pw.Document();
    final now = DateTime.now();
    final dateStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} '
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    final textDirection = _pdfDirection(isRtl: isRtl, langCode: langCode);
    final int progressPct = (project.calculateProgress() * 100).round();
    final int totalChecks = project.checklists.length;
    final int doneChecks = project.checklists.where((c) => c.isCompleted).length;
    final int openPunches = project.punchList.where((p) => p.status != PunchStatus.closed).length;
    final int closedPunches = project.punchList.where((p) => p.status == PunchStatus.closed).length;

    String safeVal(String v) {
      final s = _sanitizePdfText(v);
      return s.isEmpty ? '-' : s;
    }

    pdf.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(26),
          textDirection: textDirection,
          theme: pw.ThemeData.withFont(base: regularFont, bold: boldFont),
        ),
        header: (context) => _buildHeader(isRtl: isRtl, dateStr: dateStr),
        footer: (context) => _buildFooter(context: context, isRtl: isRtl, langCode: langCode),
        build: (context) => [
          pw.SizedBox(height: 10),
          // ترويسة المشروع ورقمه وإصداره ونسبة الإنجاز
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: _cardBg,
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: _brandBlue, width: 1.2),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Expanded(
                      child: pw.Text(
                        safeVal(project.name.isNotEmpty
                            ? project.name
                            : (isRtl ? 'مشروع هندسي' : 'Engineering Project')),
                        style: const pw.TextStyle(
                          fontSize: 15,
                          fontWeight: pw.FontWeight.bold,
                          color: _brandBlue,
                        ),
                      ),
                    ),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: pw.BoxDecoration(
                        color: _brandBlue,
                        borderRadius: pw.BorderRadius.circular(4),
                      ),
                      child: pw.Text(
                        _sanitizePdfText(
                          isRtl ? 'الإنجاز: $progressPct%' : 'Progress: $progressPct%',
                        ),
                        style: const pw.TextStyle(
                          fontSize: 10,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 6),
                pw.Text(
                  _sanitizePdfText(
                    isRtl
                        ? 'رقم المشروع: ${project.id} | الإصدار: ${safeVal(project.version)} | القطاع: ${project.sector.label(isRtl)}'
                        : 'Project ID: ${project.id} | Version: ${safeVal(project.version)} | Sector: ${project.sector.label(isRtl)}',
                  ),
                  style: const pw.TextStyle(fontSize: 9.5, color: _mutedText),
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  _sanitizePdfText(
                    isRtl
                        ? 'الموقع: ${safeVal(project.location)} | المهندس المسؤول: ${safeVal(project.leadEngineer)}'
                        : 'Location: ${safeVal(project.location)} | Lead Engineer: ${safeVal(project.leadEngineer)}',
                  ),
                  style: const pw.TextStyle(fontSize: 9.5, color: _darkText),
                ),
              ],
            ),
          ),

          // الدراسة الهندسية
          if (_sanitizePdfText(project.aiStudyText).isNotEmpty) ...[
            pw.SizedBox(height: 14),
            _buildSectionTitle(
              isRtl ? 'الدراسة الهندسية ونطاق العمل (AI)' : 'Engineering Study & Scope (AI)',
            ),
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: _cardBg,
                borderRadius: pw.BorderRadius.circular(6),
                border: pw.Border.all(color: _borderColor, width: 0.8),
              ),
              child: pw.Text(
                _cleanMarkdownForPdf(project.aiStudyText),
                style: const pw.TextStyle(
                  fontSize: 9.5,
                  color: _darkText,
                  lineSpacing: 2.2,
                ),
              ),
            ),
          ],

          // جدول الكميات BOQ
          if (project.boqItems.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            _buildSectionTitle(
              isRtl ? 'جدول الكميات والمواصفات (BOQ)' : 'Bill of Quantities (BOQ)',
            ),
            pw.Table(
              border: pw.TableBorder.all(color: _borderColor, width: 0.8),
              columnWidths: {
                0: const pw.FlexColumnWidth(1.8),
                1: const pw.FlexColumnWidth(0.7),
                2: const pw.FlexColumnWidth(0.7),
                3: const pw.FlexColumnWidth(1.5),
                4: const pw.FlexColumnWidth(1.4),
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: _cardBg),
                  children: [
                    _pdfCell(isRtl ? 'البند' : 'Item', bold: true),
                    _pdfCell(isRtl ? 'الكمية' : 'Qty', bold: true),
                    _pdfCell(isRtl ? 'الوحدة' : 'Unit', bold: true),
                    _pdfCell(isRtl ? 'المواصفة' : 'Spec', bold: true),
                    _pdfCell(isRtl ? 'ملاحظات' : 'Notes', bold: true),
                  ],
                ),
                ...project.boqItems.map(
                  (b) => pw.TableRow(
                    children: [
                      _pdfCell(safeVal(b.name)),
                      _pdfCell(b.quantity.toStringAsFixed(1)),
                      _pdfCell(safeVal(b.unit)),
                      _pdfCell(safeVal(b.specification)),
                      _pdfCell(safeVal(b.notes)),
                    ],
                  ),
                ),
              ],
            ),
          ],

          // ملخص الميزانية والمدة الزمنية
          pw.SizedBox(height: 14),
          _buildSectionTitle(
            isRtl ? 'ملخص الميزانية والمدة الزمنية' : 'Budget & Timeline Summary',
          ),
          pw.Table(
            border: pw.TableBorder.all(color: _borderColor, width: 0.8),
            columnWidths: {
              0: const pw.FlexColumnWidth(1.5),
              1: const pw.FlexColumnWidth(1.2),
            },
            children: [
              _pdfKeyValRow(
                isRtl ? 'تكلفة المواد' : 'Materials Cost',
                '${project.materialsCost.toStringAsFixed(2)} ${project.currency}',
              ),
              _pdfKeyValRow(
                isRtl ? 'تكلفة العمالة' : 'Labor Cost',
                '${project.laborCost.toStringAsFixed(2)} ${project.currency}',
              ),
              _pdfKeyValRow(
                isRtl ? 'المعدات والنقل' : 'Equipment & Transport',
                '${project.equipmentCost.toStringAsFixed(2)} ${project.currency}',
              ),
              _pdfKeyValRow(
                isRtl
                    ? 'احتياطي الطوارئ (${project.contingencyPercent.toStringAsFixed(0)}%)'
                    : 'Contingency (${project.contingencyPercent.toStringAsFixed(0)}%)',
                '${project.contingencyAmount.toStringAsFixed(2)} ${project.currency}',
              ),
              _pdfKeyValRow(
                isRtl ? 'إجمالي الميزانية التقديرية' : 'Total Estimated Budget',
                '${project.totalBudget.toStringAsFixed(2)} ${project.currency}',
                boldValue: true,
              ),
              _pdfKeyValRow(
                isRtl ? 'نظام العمل والفريق' : 'Work Schedule & Team',
                isRtl
                    ? '${project.teamSize} فنيين | ${project.totalManHours.toStringAsFixed(0)} ساعة عمل | ${project.dailyHours.toStringAsFixed(1)} س/يوم | ${project.weeklyDays} أ/أسبوع'
                    : '${project.teamSize} workers | ${project.totalManHours.toStringAsFixed(0)} man-hrs | ${project.dailyHours.toStringAsFixed(1)} h/day | ${project.weeklyDays} d/wk',
              ),
              _pdfKeyValRow(
                isRtl ? 'المدة التقديرية مقابل الفعلية' : 'Estimated vs Actual Duration',
                isRtl
                    ? 'تقديري: ${project.estimatedDays} يوم | فعلي: ${project.actualDays} يوم'
                    : 'Estimated: ${project.estimatedDays} days | Actual: ${project.actualDays} days',
              ),
            ],
          ),

          // ملخص قوائم التحقق
          pw.SizedBox(height: 14),
          _buildSectionTitle(
            isRtl
                ? 'ملخص قوائم الفحص والتحقق ($doneChecks / $totalChecks)'
                : 'Inspection Checklists Summary ($doneChecks / $totalChecks)',
          ),
          ...ChecklistStage.values.map((stage) {
            final items = project.checklists.where((c) => c.stage == stage).toList();
            if (items.isEmpty) return pw.SizedBox();
            final stageDone = items.where((c) => c.isCompleted).length;
            return pw.Container(
              margin: const pw.EdgeInsets.only(bottom: 6),
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(
                color: _cardBg,
                borderRadius: pw.BorderRadius.circular(6),
                border: pw.Border.all(color: _borderColor, width: 0.8),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: [
                  pw.Text(
                    _sanitizePdfText('${stage.label(isRtl)} ($stageDone/${items.length})'),
                    style: const pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                      color: _brandBlue,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  ...items.map(
                    (c) => pw.Padding(
                      padding: const pw.EdgeInsets.only(bottom: 3),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            _sanitizePdfText(
                              '[${c.status.shortCode()}] ${c.title(isRtl)}${c.checkedAt.isNotEmpty ? " (${c.checkedAt})" : ""}',
                            ),
                            style: const pw.TextStyle(fontSize: 9, color: _darkText),
                          ),
                          if (c.inspectorNote.trim().isNotEmpty)
                            pw.Text(
                              _sanitizePdfText(
                                isRtl
                                    ? '   ملاحظة المفتش: ${c.inspectorNote}'
                                    : '   Inspector Note: ${c.inspectorNote}',
                              ),
                              style: const pw.TextStyle(fontSize: 8.5, color: _mutedText),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),

          // سجل الملاحظات الفنية Punch List
          pw.SizedBox(height: 14),
          _buildSectionTitle(
            isRtl
                ? 'سجل الملاحظات الفنية (مفتوح/قيد المعالجة: $openPunches | مغلق: $closedPunches)'
                : 'Punch List / NCR (Open/In-Progress: $openPunches | Closed: $closedPunches)',
          ),
          if (project.punchList.isEmpty)
            pw.Text(
              _sanitizePdfText(
                isRtl ? 'لا توجد ملاحظات مسجلة.' : 'No punch items recorded.',
              ),
              style: const pw.TextStyle(fontSize: 9.5, color: _mutedText),
            )
          else
            ...project.punchList.map((p) {
              Uint8List? imgBytes;
              if (p.imageBase64 != null && p.imageBase64!.isNotEmpty) {
                try {
                  imgBytes = base64Decode(p.imageBase64!);
                } catch (_) {}
              }
              return pw.Container(
                margin: const pw.EdgeInsets.only(bottom: 8),
                padding: const pw.EdgeInsets.all(8),
                decoration: pw.BoxDecoration(
                  color: _cardBg,
                  borderRadius: pw.BorderRadius.circular(6),
                  border: pw.Border.all(color: _borderColor, width: 0.8),
                ),
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            safeVal(p.description),
                            style: const pw.TextStyle(
                              fontSize: 10,
                              fontWeight: pw.FontWeight.bold,
                              color: _darkText,
                            ),
                          ),
                          pw.SizedBox(height: 3),
                          pw.Text(
                            _sanitizePdfText(
                              isRtl
                                  ? 'الحالة: ${p.status.label(isRtl)} | الأولوية: ${p.priority.label(isRtl)} | المسؤول: ${safeVal(p.assignee)} | الموعد: ${safeVal(p.dueDate)}'
                                  : 'Status: ${p.status.label(isRtl)} | Priority: ${p.priority.label(isRtl)} | Owner: ${safeVal(p.assignee)} | Due: ${safeVal(p.dueDate)}',
                            ),
                            style: const pw.TextStyle(fontSize: 8.5, color: _mutedText),
                          ),
                        ],
                      ),
                    ),
                    if (imgBytes != null) ...[
                      pw.SizedBox(width: 8),
                      pw.ClipRRect(
                        horizontalRadius: 4,
                        verticalRadius: 4,
                        child: pw.Image(
                          pw.MemoryImage(imgBytes),
                          width: 64,
                          height: 64,
                          fit: pw.BoxFit.cover,
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),

          // خانات التوقيع الثلاث
          pw.SizedBox(height: 16),
          pw.Row(
            children: [
              _pdfSignatureBox(isRtl ? 'الإعداد' : 'Prepared By'),
              pw.SizedBox(width: 10),
              _pdfSignatureBox(isRtl ? 'المراجعة' : 'Reviewed By'),
              pw.SizedBox(width: 10),
              _pdfSignatureBox(isRtl ? 'الاعتماد' : 'Approved By'),
            ],
          ),

          // إخلاء المسؤولية الهندسية
          pw.SizedBox(height: 12),
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              color: _cardBg,
              borderRadius: pw.BorderRadius.circular(6),
              border: pw.Border.all(color: _borderColor, width: 0.7),
            ),
            child: pw.Text(
              _sanitizePdfText(
                isRtl
                    ? 'إخلاء مسؤولية هندسية: هذا التقرير ومخرجات الذكاء الاصطناعي والكميات والتكاليف الواردة فيه استرشادية فقط لمساعدة المهندس، ولا يمثل اعتماداً رسمياً أو بديلاً عن المراجعة الهندسية المعتمدة والمواصفات القياسية في الموقع.'
                    : 'Engineering Disclaimer: This report, including AI-generated study, quantities, and cost estimates, is advisory only and does not constitute official engineering certification or replace certified site engineering review.',
              ),
              style: const pw.TextStyle(fontSize: 8.5, color: _mutedText),
            ),
          ),
        ],
      ),
    );

    final pdfBytes = await pdf.save();
    final shareSubject = _sanitizePdfText(
      isRtl
          ? 'التقرير الهندسي للمشروع - Dr. Fix'
          : 'Dr. Fix Engineering Project Report',
    );
    final shareText = _sanitizePdfText(
      isRtl
          ? 'تقرير مشروع: ${safeVal(project.name)} ($progressPct%)'
          : 'Project Report: ${safeVal(project.name)} ($progressPct%)',
    );

    if (kIsWeb) {
      await Share.shareXFiles(
        [
          XFile.fromData(
            pdfBytes,
            mimeType: 'application/pdf',
            name: 'Engineering_Project_Report.pdf',
          ),
        ],
        subject: shareSubject,
        text: shareText,
        sharePositionOrigin: sharePositionOrigin,
      );
      return;
    }

    final tempDir = await getTemporaryDirectory();
    final file = File('${tempDir.path}/Engineering_Project_Report.pdf');
    await file.writeAsBytes(pdfBytes);

    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/pdf')],
      subject: shareSubject,
      text: shareText,
      sharePositionOrigin: sharePositionOrigin,
    );
  }

  static pw.Widget _pdfCell(String text, {bool bold = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      child: pw.Text(
        _sanitizePdfText(text),
        style: pw.TextStyle(
          fontSize: 9,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: _darkText,
        ),
      ),
    );
  }

  static pw.TableRow _pdfKeyValRow(
    String keyText,
    String valText, {
    bool boldValue = false,
  }) {
    return pw.TableRow(
      children: [
        pw.Container(
          color: _cardBg,
          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: pw.Text(
            _sanitizePdfText(keyText),
            style: const pw.TextStyle(
              fontSize: 9.5,
              fontWeight: pw.FontWeight.bold,
              color: _darkText,
            ),
          ),
        ),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: pw.Text(
            _sanitizePdfText(valText),
            style: pw.TextStyle(
              fontSize: 9.5,
              fontWeight: boldValue ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: boldValue ? _brandBlue : _darkText,
            ),
          ),
        ),
      ],
    );
  }

  static pw.Widget _pdfSignatureBox(String label) {
    return pw.Expanded(
      child: pw.Container(
        height: 48,
        padding: const pw.EdgeInsets.all(6),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: _borderColor, width: 0.8),
          borderRadius: pw.BorderRadius.circular(4),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              _sanitizePdfText(label),
              style: const pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
                color: _darkText,
              ),
            ),
            pw.Divider(color: _borderColor, height: 1),
          ],
        ),
      ),
    );
  }

  /// يولّد تقرير التصميم الهندسي الشامل بصيغة PDF مع نتائج الحاسبات ومذكرة AI.
  static Future<void> exportAndShareEngineeringDesignReport(
    EngineeringDesignSession session,
    bool isRtl, {
    String? langCode,
    Rect? sharePositionOrigin,
  }) async {
    final fonts = await _loadPdfFonts(isRtl: isRtl, langCode: langCode);
    final regularFont = fonts.regular;
    final boldFont = fonts.bold;

    final pdf = pw.Document();
    final now = DateTime.now();
    final dateStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} '
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    final textDirection = _pdfDirection(isRtl: isRtl, langCode: langCode);
    final discipline = findDesignDiscipline(session.disciplineId);

    String safeVal(String v) {
      final s = _sanitizePdfText(v);
      return s.isEmpty ? '-' : s;
    }

    pdf.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(26),
          textDirection: textDirection,
          theme: pw.ThemeData.withFont(base: regularFont, bold: boldFont),
        ),
        header: (context) => _buildHeader(isRtl: isRtl, dateStr: dateStr),
        footer: (context) => _buildFooter(context: context, isRtl: isRtl, langCode: langCode),
        build: (context) => [
          pw.SizedBox(height: 10),
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: _cardBg,
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: _brandBlue, width: 1.2),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Text(
                  safeVal(session.projectName.isNotEmpty
                      ? session.projectName
                      : (isRtl ? 'مذكرة التصميم الهندسي الشامل' : 'Comprehensive Engineering Design Memo')),
                  style: const pw.TextStyle(
                    fontSize: 15,
                    fontWeight: pw.FontWeight.bold,
                    color: _brandBlue,
                  ),
                ),
                pw.SizedBox(height: 5),
                pw.Text(
                  _sanitizePdfText(
                    isRtl
                        ? 'التخصص: ${discipline.name(isRtl)} | الإصدار: ${safeVal(session.version)} | المصمم: ${safeVal(session.designerName)}'
                        : 'Discipline: ${discipline.name(isRtl)} | Version: ${safeVal(session.version)} | Designer: ${safeVal(session.designerName)}',
                  ),
                  style: const pw.TextStyle(fontSize: 9.5, color: _darkText),
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  _sanitizePdfText(
                    isRtl
                        ? 'الأكواد المرجعية: ${discipline.referenceCodes.join(" / ")}'
                        : 'Reference Codes: ${discipline.referenceCodes.join(" / ")}',
                  ),
                  style: const pw.TextStyle(fontSize: 9, color: _mutedText),
                ),
              ],
            ),
          ),

          if (_sanitizePdfText(session.designBrief).isNotEmpty) ...[
            pw.SizedBox(height: 14),
            _buildSectionTitle(
              isRtl ? 'وصف ومتطلبات التصميم' : 'Design Brief & Requirements',
            ),
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: _cardBg,
                borderRadius: pw.BorderRadius.circular(6),
                border: pw.Border.all(color: _borderColor, width: 0.8),
              ),
              child: pw.Text(
                _sanitizePdfText(session.designBrief),
                style: const pw.TextStyle(fontSize: 10, color: _darkText, lineSpacing: 2.2),
              ),
            ),
          ],

          if (session.calculatorResults.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            _buildSectionTitle(
              isRtl ? 'نتائج الحاسبات الهندسية والمعادلات' : 'Engineering Calculations & Assumptions',
            ),
            pw.Table(
              border: pw.TableBorder.all(color: _borderColor, width: 0.8),
              columnWidths: {
                0: const pw.FlexColumnWidth(1.3),
                1: const pw.FlexColumnWidth(1.4),
                2: const pw.FlexColumnWidth(1.5),
                3: const pw.FlexColumnWidth(1.4),
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: _cardBg),
                  children: [
                    _pdfCell(isRtl ? 'الحاسبة' : 'Calculator', bold: true),
                    _pdfCell(isRtl ? 'المدخلات' : 'Inputs', bold: true),
                    _pdfCell(isRtl ? 'المعادلة والافتراضات' : 'Formula & Assumptions', bold: true),
                    _pdfCell(isRtl ? 'النتيجة' : 'Result', bold: true),
                  ],
                ),
                ...session.calculatorResults.map(
                  (c) => pw.TableRow(
                    children: [
                      _pdfCell(safeVal(c.calculatorName)),
                      _pdfCell(safeVal(c.inputsSummary)),
                      _pdfCell(safeVal(c.formulaAndAssumptions)),
                      _pdfCell(safeVal(c.resultSummary), bold: true),
                    ],
                  ),
                ),
              ],
            ),
          ],

          if (_cleanMarkdownForPdf(session.aiDesignMemo).isNotEmpty) ...[
            pw.SizedBox(height: 14),
            _buildSectionTitle(
              isRtl ? 'مذكرة التصميم الهندسي وقائمة المواد (BOM)' : 'Engineering Design Memo & BOM',
            ),
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: _cardBg,
                borderRadius: pw.BorderRadius.circular(6),
                border: pw.Border.all(color: _borderColor, width: 0.8),
              ),
              child: pw.Text(
                _cleanMarkdownForPdf(session.aiDesignMemo),
                style: const pw.TextStyle(fontSize: 9.5, color: _darkText, lineSpacing: 2.2),
              ),
            ),
          ],

          if (_sanitizePdfText(session.notes).isNotEmpty) ...[
            pw.SizedBox(height: 14),
            _buildSectionTitle(
              isRtl ? 'ملاحظات المصمم' : 'Designer Notes',
            ),
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: _cardBg,
                borderRadius: pw.BorderRadius.circular(6),
                border: pw.Border.all(color: _borderColor, width: 0.8),
              ),
              child: pw.Text(
                _sanitizePdfText(session.notes),
                style: const pw.TextStyle(fontSize: 9.5, color: _darkText),
              ),
            ),
          ],

          pw.SizedBox(height: 14),
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              color: _cardBg,
              borderRadius: pw.BorderRadius.circular(6),
              border: pw.Border.all(color: _borderColor, width: 0.7),
            ),
            child: pw.Text(
              _sanitizePdfText(
                isRtl
                    ? 'إخلاء مسؤولية هندسية: هذا التقرير ونتائج الحاسبات ومذكرة الذكاء الاصطناعي استرشادية ومبدئية فقط، وتحتاج مراجعة واعتماد مهندس مختص قبل التنفيذ أو الشراء.'
                    : 'Engineering Disclaimer: This design report, including calculator outputs and AI design memo, is preliminary and advisory only. Qualified engineer review and approval are required prior to procurement or execution.',
              ),
              style: const pw.TextStyle(fontSize: 8.5, color: _mutedText),
            ),
          ),
        ],
      ),
    );

    final pdfBytes = await pdf.save();
    final shareSubject = _sanitizePdfText(
      isRtl
          ? 'تقرير التصميم الهندسي الشامل - Dr. Fix'
          : 'Dr. Fix Engineering Design Report',
    );
    final shareText = _sanitizePdfText(
      isRtl
          ? 'مذكرة التصميم: ${safeVal(session.projectName)}'
          : 'Design Memo: ${safeVal(session.projectName)}',
    );

    if (kIsWeb) {
      await Share.shareXFiles(
        [
          XFile.fromData(
            pdfBytes,
            mimeType: 'application/pdf',
            name: 'DrFix_Engineering_Design_Report.pdf',
          ),
        ],
        subject: shareSubject,
        text: shareText,
        sharePositionOrigin: sharePositionOrigin,
      );
      return;
    }

    final tempDir = await getTemporaryDirectory();
    final file = File('${tempDir.path}/DrFix_Engineering_Design_Report.pdf');
    await file.writeAsBytes(pdfBytes);

    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/pdf')],
      subject: shareSubject,
      text: shareText,
      sharePositionOrigin: sharePositionOrigin,
    );
  }

  /// يولّد بطاقة العطل الموثق من الموسوعة الهندسية بصيغة PDF متعددة اللغات (RTL/LTR).
  static Future<void> exportAndShareVerifiedFaultReport(
    VerifiedFault fault,
    bool isRtl, {
    String? langCode,
    Rect? sharePositionOrigin,
  }) async {
    final fonts = await _loadPdfFonts(isRtl: isRtl, langCode: langCode);
    final regularFont = fonts.regular;
    final boldFont = fonts.bold;

    final pdf = pw.Document();
    final now = DateTime.now();
    final dateStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} '
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    final faultDate =
        '${fault.createdAt.year}-${fault.createdAt.month.toString().padLeft(2, '0')}-${fault.createdAt.day.toString().padLeft(2, '0')}';

    final textDirection = _pdfDirection(isRtl: isRtl, langCode: langCode);

    pdf.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(28),
          textDirection: textDirection,
          theme: pw.ThemeData.withFont(base: regularFont, bold: boldFont),
        ),
        header: (context) => _buildHeader(isRtl: isRtl, dateStr: dateStr),
        footer: (context) => _buildFooter(context: context, isRtl: isRtl, langCode: langCode),
        build: (context) => [
          pw.SizedBox(height: 12),
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: _cardBg,
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: _brandBlue, width: 1.2),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Text(
                  _sanitizePdfText(
                    isRtl
                        ? 'بطاقة عطل هندسي موثق — موسوعة Dr. Fix'
                        : 'Verified Engineering Fault Card — Dr. Fix',
                  ),
                  style: const pw.TextStyle(
                    fontSize: 14,
                    fontWeight: pw.FontWeight.bold,
                    color: _brandBlue,
                  ),
                ),
                pw.SizedBox(height: 6),
                pw.Text(
                  _sanitizePdfText(fault.title),
                  style: const pw.TextStyle(
                    fontSize: 13,
                    fontWeight: pw.FontWeight.bold,
                    color: _darkText,
                  ),
                ),
                pw.SizedBox(height: 6),
                pw.Text(
                  _sanitizePdfText(
                    isRtl
                        ? 'القطاع: ${fault.sector} | الكاتب الموثق: ${fault.authorName} | التاريخ: $faultDate'
                        : 'Sector: ${fault.sector} | Verified Author: ${fault.authorName} | Date: $faultDate',
                  ),
                  style: const pw.TextStyle(fontSize: 9.5, color: _mutedText),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 14),
          _buildSectionTitle(
            isRtl
                ? 'التفاصيل الهندسية وخطوات الحل المعتمد'
                : 'Engineering Details & Verified Solution',
          ),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: _cardBg,
              borderRadius: pw.BorderRadius.circular(6),
              border: pw.Border.all(color: _borderColor, width: 0.8),
            ),
            child: pw.Text(
              _sanitizePdfText(fault.description),
              style: const pw.TextStyle(
                fontSize: 10.5,
                color: _darkText,
                lineSpacing: 2.5,
              ),
            ),
          ),
        ],
      ),
    );

    final pdfBytes = await pdf.save();
    final shareSubject = _sanitizePdfText(
      isRtl
          ? 'عطل موثق - موسوعة Dr. Fix'
          : 'Verified Fault - Dr. Fix Encyclopedia',
    );
    final shareText = _sanitizePdfText(fault.title);

    if (kIsWeb) {
      await Share.shareXFiles(
        [
          XFile.fromData(
            pdfBytes,
            mimeType: 'application/pdf',
            name: 'DrFix_Verified_Fault.pdf',
          ),
        ],
        subject: shareSubject,
        text: shareText,
        sharePositionOrigin: sharePositionOrigin,
      );
      return;
    }

    final tempDir = await getTemporaryDirectory();
    final file = File('${tempDir.path}/DrFix_Verified_Fault.pdf');
    await file.writeAsBytes(pdfBytes);

    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/pdf')],
      subject: shareSubject,
      text: shareText,
      sharePositionOrigin: sharePositionOrigin,
    );
  }

  /// يولّد ملف PDF لمناقشة مجتمع الخبرات (السؤال والحلول المعتمدة) متعدد اللغات.
  static Future<void> exportAndShareForumPostReport({
    required ForumPost post,
    required List<ForumReply> approvedReplies,
    required bool isRtl,
    String? langCode,
    Rect? sharePositionOrigin,
  }) async {
    final fonts = await _loadPdfFonts(isRtl: isRtl, langCode: langCode);
    final regularFont = fonts.regular;
    final boldFont = fonts.bold;

    final pdf = pw.Document();
    final now = DateTime.now();
    final dateStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} '
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    final textDirection = _pdfDirection(isRtl: isRtl, langCode: langCode);

    pdf.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(28),
          textDirection: textDirection,
          theme: pw.ThemeData.withFont(base: regularFont, bold: boldFont),
        ),
        header: (context) => _buildHeader(isRtl: isRtl, dateStr: dateStr),
        footer: (context) => _buildFooter(context: context, isRtl: isRtl, langCode: langCode),
        build: (context) => [
          pw.SizedBox(height: 12),
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: _cardBg,
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: _brandBlue, width: 1.2),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Text(
                  _sanitizePdfText(
                    isRtl
                        ? 'مناقشة مجتمع تبادل الخبرات — Dr. Fix'
                        : 'Experts Community Forum Discussion — Dr. Fix',
                  ),
                  style: const pw.TextStyle(
                    fontSize: 13.5,
                    fontWeight: pw.FontWeight.bold,
                    color: _brandBlue,
                  ),
                ),
                pw.SizedBox(height: 6),
                pw.Text(
                  _sanitizePdfText(post.title),
                  style: const pw.TextStyle(
                    fontSize: 13,
                    fontWeight: pw.FontWeight.bold,
                    color: _darkText,
                  ),
                ),
                pw.SizedBox(height: 5),
                pw.Text(
                  _sanitizePdfText(
                    isRtl
                        ? 'القسم: ${post.category} | الكاتب: ${post.author} (${post.specialty})'
                        : 'Category: ${post.category} | Author: ${post.author} (${post.specialty})',
                  ),
                  style: const pw.TextStyle(fontSize: 9.5, color: _mutedText),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 12),
          _buildSectionTitle(
            isRtl ? 'وصف المشكلة الهندسية' : 'Problem Description',
          ),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: _cardBg,
              borderRadius: pw.BorderRadius.circular(6),
              border: pw.Border.all(color: _borderColor, width: 0.8),
            ),
            child: pw.Text(
              _sanitizePdfText(post.description),
              style: const pw.TextStyle(
                fontSize: 10.5,
                color: _darkText,
                lineSpacing: 2.3,
              ),
            ),
          ),
          pw.SizedBox(height: 14),
          _buildSectionTitle(
            isRtl
                ? 'الحلول والردود الفنية المعتمدة (${approvedReplies.length})'
                : 'Verified Technical Solutions (${approvedReplies.length})',
          ),
          if (approvedReplies.isEmpty)
            pw.Text(
              _sanitizePdfText(
                isRtl
                    ? 'لا توجد ردود معتمدة بعد.'
                    : 'No verified solutions recorded yet.',
              ),
              style: const pw.TextStyle(fontSize: 10, color: _mutedText),
            )
          else
            ...approvedReplies.asMap().entries.map((entry) {
              final idx = entry.key;
              final reply = entry.value;
              final bool isBest = idx == 0;
              return pw.Container(
                margin: const pw.EdgeInsets.only(bottom: 8),
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  color: _cardBg,
                  borderRadius: pw.BorderRadius.circular(6),
                  border: pw.Border.all(
                    color: isBest ? const PdfColor.fromInt(0xFF059669) : _borderColor,
                    width: isBest ? 1.1 : 0.8,
                  ),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text(
                          _sanitizePdfText('${reply.author} (${reply.specialty})'),
                          style: const pw.TextStyle(
                            fontSize: 10,
                            fontWeight: pw.FontWeight.bold,
                            color: _brandBlue,
                          ),
                        ),
                        if (isBest)
                          pw.Text(
                            _sanitizePdfText(
                              isRtl ? '[حل معتمد]' : '[Verified Solution]',
                            ),
                            style: const pw.TextStyle(
                              fontSize: 9,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColor.fromInt(0xFF047857),
                            ),
                          ),
                      ],
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      _sanitizePdfText(reply.content),
                      style: const pw.TextStyle(
                        fontSize: 10,
                        color: _darkText,
                        lineSpacing: 2.2,
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );

    final pdfBytes = await pdf.save();
    final shareSubject = _sanitizePdfText(
      isRtl
          ? 'مناقشة فنية - مجتمع Dr. Fix'
          : 'Technical Discussion - Dr. Fix Forum',
    );
    final shareText = _sanitizePdfText(post.title);

    if (kIsWeb) {
      await Share.shareXFiles(
        [
          XFile.fromData(
            pdfBytes,
            mimeType: 'application/pdf',
            name: 'DrFix_Forum_Discussion.pdf',
          ),
        ],
        subject: shareSubject,
        text: shareText,
        sharePositionOrigin: sharePositionOrigin,
      );
      return;
    }

    final tempDir = await getTemporaryDirectory();
    final file = File('${tempDir.path}/DrFix_Forum_Discussion.pdf');
    await file.writeAsBytes(pdfBytes);

    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/pdf')],
      subject: shareSubject,
      text: shareText,
      sharePositionOrigin: sharePositionOrigin,
    );
  }

  /// يولّد ملخص الاستشارة الهندسية بصيغة PDF متضمناً الرقم المرجعي DRF-XXXX.
  static Future<void> exportAndShareConsultationReport({
    required Map<String, dynamic> consultation,
    required bool isRtl,
    String? langCode,
    Rect? sharePositionOrigin,
  }) async {
    final fonts = await _loadPdfFonts(isRtl: isRtl, langCode: langCode);
    final regularFont = fonts.regular;
    final boldFont = fonts.bold;

    final pdf = pw.Document();
    final now = DateTime.now();
    final dateStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} '
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    final textDirection = _pdfDirection(isRtl: isRtl, langCode: langCode);

    String safeVal(dynamic v) {
      final s = _sanitizePdfText(_cleanMarkdownForPdf(v?.toString() ?? ''));
      return s.isEmpty ? '-' : s;
    }

    final refCode = safeVal(consultation['refCode']);
    final title = safeVal(consultation['title']);
    final discipline = safeVal(consultation['discipline']);
    final consultType = safeVal(consultation['consultationType']);
    final status = safeVal(consultation['status'] ?? 'pending');
    final createdAt = safeVal(consultation['createdAt']);
    final description = safeVal(consultation['description']);
    final responseNote = safeVal(consultation['responseNote'] ?? consultation['reply']);

    pdf.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(28),
          textDirection: textDirection,
          theme: pw.ThemeData.withFont(base: regularFont, bold: boldFont),
        ),
        header: (context) => _buildHeader(isRtl: isRtl, dateStr: dateStr),
        footer: (context) => _buildFooter(context: context, isRtl: isRtl, langCode: langCode),
        build: (context) => [
          pw.SizedBox(height: 12),
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: _cardBg,
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: _brandBlue, width: 1.2),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Expanded(
                      child: pw.Text(
                        _sanitizePdfText(
                          isRtl
                              ? 'ملخص الاستشارة الهندسية - Dr. Fix'
                              : 'Engineering Consultation Summary - Dr. Fix',
                        ),
                        style: const pw.TextStyle(
                          fontSize: 14,
                          fontWeight: pw.FontWeight.bold,
                          color: _brandBlue,
                        ),
                      ),
                    ),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: pw.BoxDecoration(
                        color: _brandBlue,
                        borderRadius: pw.BorderRadius.circular(4),
                      ),
                      child: pw.Text(
                        _sanitizePdfText(refCode),
                        style: const pw.TextStyle(
                          fontSize: 10,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 8),
                pw.Text(
                  title,
                  style: const pw.TextStyle(
                    fontSize: 13,
                    fontWeight: pw.FontWeight.bold,
                    color: _darkText,
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 14),
          _buildSectionTitle(
            isRtl ? 'بيانات الطلب' : 'Consultation Details',
          ),
          pw.Table(
            border: pw.TableBorder.all(color: _borderColor, width: 0.8),
            columnWidths: {
              0: const pw.FlexColumnWidth(1.2),
              1: const pw.FlexColumnWidth(1.6),
            },
            children: [
              _pdfKeyValRow(isRtl ? 'الرقم المرجعي' : 'Reference Code', refCode, boldValue: true),
              _pdfKeyValRow(isRtl ? 'التخصص الهندسي' : 'Discipline', discipline),
              _pdfKeyValRow(isRtl ? 'نوع الاستشارة' : 'Consultation Type', consultType),
              _pdfKeyValRow(isRtl ? 'حالة الطلب' : 'Status', status),
              _pdfKeyValRow(isRtl ? 'تاريخ الإرسال' : 'Submitted At', createdAt),
            ],
          ),
          pw.SizedBox(height: 14),
          _buildSectionTitle(
            isRtl ? 'وصف المشكلة / الاستفسار' : 'Problem / Inquiry Description',
          ),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: _cardBg,
              borderRadius: pw.BorderRadius.circular(6),
              border: pw.Border.all(color: _borderColor, width: 0.8),
            ),
            child: pw.Text(
              description,
              style: const pw.TextStyle(
                fontSize: 10.5,
                color: _darkText,
                lineSpacing: 2.3,
              ),
            ),
          ),
          if (responseNote != '-') ...[
            pw.SizedBox(height: 14),
            _buildSectionTitle(
              isRtl ? 'الرد / الملاحظات الهندسية' : 'Engineering Response / Notes',
            ),
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: _cardBg,
                borderRadius: pw.BorderRadius.circular(6),
                border: pw.Border.all(color: _borderColor, width: 0.8),
              ),
              child: pw.Text(
                responseNote,
                style: const pw.TextStyle(
                  fontSize: 10.5,
                  color: _darkText,
                  lineSpacing: 2.3,
                ),
              ),
            ),
          ],
        ],
      ),
    );

    final pdfBytes = await pdf.save();
    final shareSubject = _sanitizePdfText(
      isRtl
          ? 'استشارة هندسية ($refCode) - Dr. Fix'
          : 'Engineering Consultation ($refCode) - Dr. Fix',
    );
    final shareText = _sanitizePdfText('$refCode - $title');

    if (kIsWeb) {
      await Share.shareXFiles(
        [
          XFile.fromData(
            pdfBytes,
            mimeType: 'application/pdf',
            name: 'DrFix_Consultation_$refCode.pdf',
          ),
        ],
        subject: shareSubject,
        text: shareText,
        sharePositionOrigin: sharePositionOrigin,
      );
      return;
    }

    final tempDir = await getTemporaryDirectory();
    final file = File('${tempDir.path}/DrFix_Consultation_$refCode.pdf');
    await file.writeAsBytes(pdfBytes);

    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/pdf')],
      subject: shareSubject,
      text: shareText,
      sharePositionOrigin: sharePositionOrigin,
    );
  }
}
