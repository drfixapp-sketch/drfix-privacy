import 'dart:io';
import 'dart:ui' show Rect;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import '../models/diagnostic_report_model.dart';
import '../../presentation/widgets/contextual_diagnostic_chat_sheet.dart';

/// خدمة توليد ومشاركة ملخص تقرير التشخيص الكامل بصيغة PDF
class PdfExportService {
  static const _brandBlue = PdfColor.fromInt(0xFF0F75BC);
  static const _darkText = PdfColor.fromInt(0xFF1E293B);
  static const _mutedText = PdfColor.fromInt(0xFF64748B);
  static const _cardBg = PdfColor.fromInt(0xFFF8FAFC);
  static const _borderColor = PdfColor.fromInt(0xFFE2E8F0);
  static const _dangerBg = PdfColor.fromInt(0xFFFEF2F2);
  static const _dangerText = PdfColor.fromInt(0xFF991B1B);

  /// يولّد ملف PDF منسقاً باللغة المختارة (RTL للعربية / LTR للإنجليزية) ويفتحه للمشاركة الفورية.
  static Future<void> exportAndShareReport({
    required DiagnosticReportModel report,
    required List<DiagnosticChatMessage> chatHistory,
    required bool isRtl,
    Rect? sharePositionOrigin,
  }) async {
    final regularData = await rootBundle.load('assets/fonts/Tajawal-Regular.ttf');
    final boldData = await rootBundle.load('assets/fonts/Tajawal-Bold.ttf');
    final regularFont = pw.Font.ttf(regularData);
    final boldFont = pw.Font.ttf(boldData);

    final pdf = pw.Document();
    final now = DateTime.now();
    final dateStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} '
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    final textDirection = isRtl ? pw.TextDirection.rtl : pw.TextDirection.ltr;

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
        footer: (context) => _buildFooter(context: context, isRtl: isRtl),
        build: (context) => [
          pw.SizedBox(height: 12),
          _buildPrimarySection(report: report, isRtl: isRtl),
          if (report.differentialDiagnoses.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            _buildDifferentialSection(report: report, isRtl: isRtl),
          ],
          if (report.actionableSteps.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            _buildStepsSection(report: report, isRtl: isRtl),
          ],
          if (report.oshaSafetyAlerts.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            _buildSafetySection(report: report, isRtl: isRtl),
          ],
          if (chatHistory.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            _buildChatSection(chatHistory: chatHistory, isRtl: isRtl),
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
                isRtl
                    ? 'تقرير التشخيص الهندسي الذكي'
                    : 'Smart Engineering Diagnostic Report',
                style: const pw.TextStyle(fontSize: 11, color: _mutedText),
              ),
            ],
          ),
          pw.Text(
            isRtl ? 'التاريخ: $dateStr' : 'Date: $dateStr',
            style: const pw.TextStyle(fontSize: 10, color: _mutedText),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildFooter({
    required pw.Context context,
    required bool isRtl,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(top: 8),
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: _borderColor, width: 0.8)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'Dr. Fix AI Maintenance Assistant',
            style: const pw.TextStyle(fontSize: 9, color: _mutedText),
          ),
          pw.Text(
            isRtl
                ? 'صفحة ${context.pageNumber} من ${context.pagesCount}'
                : 'Page ${context.pageNumber} of ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 9, color: _mutedText),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildSectionTitle(String title) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 6),
      child: pw.Text(
        title,
        style: const pw.TextStyle(
          fontSize: 13,
          fontWeight: pw.FontWeight.bold,
          color: _brandBlue,
        ),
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
                  primary.faultName,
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
              primary.mechanicalExplanation,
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
                    item.faultName,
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
                    entry.value,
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
            isRtl ? 'تنبيهات السلامة المهنية (OSHA)' : 'Safety Alerts (OSHA)',
            style: const pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: _dangerText,
            ),
          ),
          pw.SizedBox(height: 5),
          ...report.oshaSafetyAlerts.map(
            (alert) => pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 3),
              child: pw.Text(
                '- $alert',
                style: const pw.TextStyle(fontSize: 10, color: _dangerText),
              ),
            ),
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
                  msg.text,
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
}
