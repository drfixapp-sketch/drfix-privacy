import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:dr_fix/data/models/verified_fault_model.dart';
import 'package:dr_fix/data/services/pdf_export_service.dart';
import 'package:dr_fix/main.dart';

/// شاشة تفاصيل العطل الموثق في الموسوعة الهندسية
class VerifiedFaultDetailScreen extends ConsumerStatefulWidget {
  final VerifiedFault fault;

  const VerifiedFaultDetailScreen({Key? key, required this.fault})
      : super(key: key);

  @override
  ConsumerState<VerifiedFaultDetailScreen> createState() =>
      _VerifiedFaultDetailScreenState();
}

class _VerifiedFaultDetailScreenState
    extends ConsumerState<VerifiedFaultDetailScreen> {
  static const Color _brandBlue = Color(0xFF0F75BC);
  static const Color _brandBlueLight = Color(0xFF1988D8);
  bool _isExportingPdf = false;

  Future<void> _exportFaultPdf(BuildContext btnCtx, bool isRtl) async {
    if (_isExportingPdf) return;
    setState(() => _isExportingPdf = true);
    try {
      final box = btnCtx.findRenderObject() as RenderBox?;
      final origin = box != null ? box.localToGlobal(Offset.zero) & box.size : null;
      await PdfExportService.exportAndShareVerifiedFaultReport(
        widget.fault,
        isRtl,
        sharePositionOrigin: origin,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red.shade700,
            content: Text(
              isRtl ? 'تعذر تصدير ملف PDF: $e' : 'PDF export failed: $e',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isExportingPdf = false);
    }
  }

  Future<void> _searchSparePartsInMaps(bool isRtl) async {
    final fault = widget.fault;
    final query = isRtl
        ? 'قطع غيار وصيانة ${fault.sector} ${fault.title} قريبة مني'
        : '${fault.sector} ${fault.title} spare parts repair near me';
    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': query,
    });
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && mounted) {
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
    final isRtl = ref.watch(localeProvider).languageCode == 'ar';
    final fault = widget.fault;

    return Directionality(
      textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: AppBar(
          title: Text(
            isRtl ? 'تفاصيل العطل الموثق' : 'Verified Fault Details',
            style: const TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          centerTitle: true,
          backgroundColor: _brandBlue,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // ── بطاقة المعلومات الرأسية ──
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.verified_rounded,
                                  color: _brandBlue, size: 16),
                              const SizedBox(width: 6),
                              Text(
                                fault.authorName,
                                style: const TextStyle(
                                  fontFamily: 'Tajawal',
                                  fontSize: 12,
                                  color: _brandBlue,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: _brandBlue.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  fault.sector,
                                  style: const TextStyle(
                                    fontFamily: 'Tajawal',
                                    fontSize: 11,
                                    color: _brandBlue,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            fault.title,
                            style: const TextStyle(
                              fontFamily: 'Tajawal',
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1E293B),
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              const Icon(Icons.visibility_outlined,
                                  size: 14, color: Color(0xFF64748B)),
                              const SizedBox(width: 4),
                              Text(
                                '${fault.viewsCount} ${isRtl ? 'مشاهدة' : 'views'}',
                                style: const TextStyle(
                                    fontFamily: 'Tajawal',
                                    fontSize: 12,
                                    color: Color(0xFF64748B)),
                              ),
                              const SizedBox(width: 14),
                              const Icon(Icons.calendar_today_outlined,
                                  size: 13, color: Color(0xFF64748B)),
                              const SizedBox(width: 4),
                              Text(
                                '${fault.createdAt.year}/${fault.createdAt.month.toString().padLeft(2, '0')}/${fault.createdAt.day.toString().padLeft(2, '0')}',
                                style: const TextStyle(
                                    fontFamily: 'Tajawal',
                                    fontSize: 12,
                                    color: Color(0xFF64748B)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // ── قسم التفاصيل الكاملة ──
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.description_outlined,
                                  color: _brandBlue, size: 18),
                              const SizedBox(width: 6),
                              Text(
                                isRtl
                                    ? 'التفاصيل الهندسية الكاملة'
                                    : 'Full Engineering Details',
                                style: const TextStyle(
                                  fontFamily: 'Tajawal',
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF1E293B),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          const Divider(height: 1, color: Color(0xFFF1F5F9)),
                          const SizedBox(height: 10),
                          Text(
                            fault.description,
                            style: const TextStyle(
                              fontFamily: 'Tajawal',
                              fontSize: 13,
                              height: 1.7,
                              color: Color(0xFF334155),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // ── شارة الاعتماد ──
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD1FAE5),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF10B981)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.verified_user_outlined,
                              color: Color(0xFF047857), size: 16),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              isRtl
                                  ? 'هذا العطل موثق ومعتمد من فريق Dr. Fix الهندسي'
                                  : 'This fault is documented & verified by Dr. Fix engineering team',
                              style: const TextStyle(
                                fontFamily: 'Tajawal',
                                fontSize: 11.5,
                                color: Color(0xFF047857),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // ── أزرار الإجراءات العملية: PDF + الخرائط المحلية ──
                    Builder(
                      builder: (btnCtx) => Container(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [_brandBlue, _brandBlueLight],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: _isExportingPdf
                              ? null
                              : () => _exportFaultPdf(btnCtx, isRtl),
                          icon: _isExportingPdf
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.picture_as_pdf_rounded,
                                  size: 20),
                          label: Text(
                            isRtl
                                ? 'تصدير ومشاركة العطل PDF'
                                : 'Export & Share Fault PDF',
                            style: const TextStyle(
                                fontSize: 13.5, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _brandBlue,
                        side: BorderSide(
                            color: _brandBlue.withValues(alpha: 0.45)),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () => _searchSparePartsInMaps(isRtl),
                      icon: const Icon(Icons.location_on_rounded, size: 19),
                      label: Text(
                        isRtl
                            ? 'البحث عن قطع الغيار في الخرائط المحلية'
                            : 'Search Spare Parts in Local Maps',
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(height: 20),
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
