import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:dr_fix/core/localization/app_translations.dart';
import 'package:dr_fix/data/models/design_disciplines_config.dart';
import 'package:dr_fix/data/models/engineering_design_model.dart';
import 'package:dr_fix/data/models/engineering_project_model.dart';
import 'package:dr_fix/data/models/motor_rewinding_card_model.dart';
import 'package:dr_fix/data/models/unified_history_item.dart';
import 'package:dr_fix/data/services/history_service.dart';
import 'package:dr_fix/data/services/motor_rewinding_storage_service.dart';
import 'package:dr_fix/data/services/pdf_export_service.dart';
import 'package:dr_fix/data/services/project_storage_service.dart';
import 'package:dr_fix/main.dart';
import 'package:dr_fix/presentation/providers/auth_provider.dart';
import 'package:dr_fix/presentation/screens/comprehensive_design_screen.dart';
import 'package:dr_fix/presentation/screens/diagnostic_report_screen.dart';
import 'package:dr_fix/presentation/screens/engineering_consultations_screen.dart';
import 'package:dr_fix/presentation/screens/engineering_projects_screen.dart';
import 'package:dr_fix/presentation/screens/motor_rewinding_screen.dart';
import 'package:dr_fix/presentation/widgets/ai_report_state_notifier.dart';
import 'package:dr_fix/presentation/widgets/custom_drawer.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({Key? key}) : super(key: key);

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  static const Color _brandBlue = Color(0xFF0F75BC);
  static const Color _brandBlueLight = Color(0xFF1988D8);

  List<UnifiedHistoryItem> _allItems = [];
  List<UnifiedHistoryItem> _filteredItems = [];
  bool _isLoading = true;
  String? _exportingItemId;

  HistoryTrackType _selectedTrack = HistoryTrackType.diagnostics;
  String _statusFilter = 'all'; // all, solved, open
  String _categoryFilter = 'all';

  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadAllHistory();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String? get _activeUid {
    final authState = ref.read(authProvider);
    if (authState.status == AuthStatus.authenticated &&
        authState.user != null &&
        !authState.user!.isGuest) {
      return authState.user!.uid;
    }
    return null;
  }

  DateTime _parseDateSafe(String? raw) {
    if (raw == null || raw.trim().isEmpty) return DateTime(2000);
    final normalized = raw.trim().replaceFirst(' ', 'T');
    return DateTime.tryParse(normalized) ?? DateTime(2000);
  }

  String _formatDateLabel(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '';
    final clean = raw.trim().replaceFirst('T', ' ');
    return clean.length >= 16 ? clean.substring(0, 16) : clean;
  }

  Future<void> _loadAllHistory() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    final isRtl = ref.read(localeProvider).languageCode == 'ar';
    final uid = _activeUid;

    // 1. الصيانة والتشخيص
    final List<AIReportState> diagReports;
    if (uid != null) {
      diagReports = await HistorySyncService.syncCloudAndLocal(uid);
    } else {
      diagReports = await DiagnosisHistoryManager.getHistory(uid: uid);
    }

    // 2. ورشة لف المحركات
    final motorCards = await MotorRewindingStorageService.loadCards(uid: uid);

    // 3. التصميم الهندسي الشامل
    final designSessions = await ComprehensiveDesignScreen.loadSavedSessions(uid: uid);

    // 4. المشاريع الهندسية
    final projects = await ProjectStorageService.loadProjects(uid: uid);

    // 5. الاستشارات الهندسية
    final consultations = await EngineeringConsultationsScreen.loadAllConsultations(uid: uid);

    final List<UnifiedHistoryItem> combined = [];

    for (final r in diagReports) {
      final title = (r.deviceName?.trim().isNotEmpty == true)
          ? r.deviceName!.trim()
          : (isRtl ? 'جهاز غير معروف' : 'Unknown Device');
      final part = isRtl ? r.partNameAr : r.partNameEn;
      final cat = r.categoryName ?? (isRtl ? 'أخرى' : 'Other');
      combined.add(
        UnifiedHistoryItem(
          id: 'DIAG_${r.deviceName}_${r.categoryName}_${r.dateStr}',
          track: HistoryTrackType.diagnostics,
          title: title,
          subtitle: part,
          badgeLabel: cat,
          dateStr: _formatDateLabel(r.dateStr),
          sortDate: _parseDateSafe(r.dateStr),
          isSolvedOrClosed: r.diagnosisSolved || r.diagnosisCompleted,
          searchableText:
              '$title $cat ${r.partNameAr} ${r.partNameEn} ${r.currentStatusAr} ${r.currentStatusEn}'.toLowerCase(),
          payload: r,
        ),
      );
    }

    for (final c in motorCards) {
      final title = c.displayTitle(isRtl);
      final sub = '${c.slotsCount} Slots • ${c.coilPitch} • ${c.connectionType}';
      combined.add(
        UnifiedHistoryItem(
          id: c.id,
          track: HistoryTrackType.motorRewinding,
          title: title,
          subtitle: sub,
          badgeLabel: c.connectionType,
          dateStr: _formatDateLabel(c.updatedAt),
          sortDate: _parseDateSafe(c.updatedAt),
          isSolvedOrClosed: c.turnsCount.trim().isNotEmpty && c.wireGauge.trim().isNotEmpty,
          searchableText:
              '$title ${c.power} ${c.voltage} ${c.rpm} ${c.connectionType} ${c.wireGauge} ${c.notes}'.toLowerCase(),
          payload: c,
        ),
      );
    }

    for (final s in designSessions) {
      final disc = findDesignDiscipline(s.disciplineId);
      final title = s.projectName.trim().isNotEmpty
          ? s.projectName.trim()
          : (s.subTemplateTitle.trim().isNotEmpty
              ? s.subTemplateTitle.trim()
              : disc.name(isRtl));
      final sub = s.designBrief.trim().isNotEmpty
          ? s.designBrief.trim()
          : (isRtl ? 'جلسة تصميم هندسي' : 'Engineering Design Session');
      combined.add(
        UnifiedHistoryItem(
          id: s.id,
          track: HistoryTrackType.engineeringDesign,
          title: title,
          subtitle: sub,
          badgeLabel: disc.name(isRtl),
          dateStr: _formatDateLabel(s.updatedAt),
          sortDate: _parseDateSafe(s.updatedAt),
          isSolvedOrClosed: s.aiDesignMemo.trim().isNotEmpty,
          searchableText:
              '$title ${disc.name(true)} ${disc.name(false)} ${s.designerName} ${s.designBrief} ${s.notes}'.toLowerCase(),
          payload: s,
        ),
      );
    }

    for (final p in projects) {
      final title = p.name.trim().isNotEmpty
          ? p.name.trim()
          : (isRtl ? 'مشروع هندسي' : 'Engineering Project');
      final pct = (p.calculateProgress() * 100).round();
      final sub = isRtl
          ? 'الإنجاز: $pct% • ${p.location.isNotEmpty ? p.location : p.sector.label(true)}'
          : 'Progress: $pct% • ${p.location.isNotEmpty ? p.location : p.sector.label(false)}';
      combined.add(
        UnifiedHistoryItem(
          id: p.id,
          track: HistoryTrackType.engineeringProject,
          title: title,
          subtitle: sub,
          badgeLabel: p.sector.label(isRtl),
          dateStr: _formatDateLabel(p.updatedAt),
          sortDate: _parseDateSafe(p.updatedAt),
          isSolvedOrClosed: pct >= 80,
          searchableText:
              '$title ${p.location} ${p.leadEngineer} ${p.sector.label(true)} ${p.sector.label(false)}'.toLowerCase(),
          payload: p,
        ),
      );
    }

    for (final m in consultations) {
      final refCode = (m['refCode'] ?? 'DRF-0000').toString();
      final title = (m['title'] ?? refCode).toString();
      final desc = (m['description'] ?? '').toString();
      final discipline = (m['discipline'] ?? '').toString();
      final status = (m['status'] ?? 'pending').toString().toLowerCase();
      final createdAt = (m['createdAt'] ?? '').toString();
      combined.add(
        UnifiedHistoryItem(
          id: refCode,
          track: HistoryTrackType.consultation,
          title: title,
          subtitle: desc.isNotEmpty ? desc : refCode,
          badgeLabel: refCode,
          dateStr: _formatDateLabel(createdAt),
          sortDate: _parseDateSafe(createdAt),
          isSolvedOrClosed: status == 'answered' || status == 'closed',
          searchableText: '$refCode $title $desc $discipline $status'.toLowerCase(),
          payload: m,
        ),
      );
    }

    combined.sort((a, b) => b.sortDate.compareTo(a.sortDate));

    if (!mounted) return;
    setState(() {
      _allItems = combined;
      _isLoading = false;
      _applyFilters();
    });
  }

  void _applyFilters() {
    final query = _searchController.text.trim().toLowerCase();
    setState(() {
      _filteredItems = _allItems.where((item) {
        if (item.track != _selectedTrack) return false;
        if (_statusFilter == 'solved' && !item.isSolvedOrClosed) return false;
        if (_statusFilter == 'open' && item.isSolvedOrClosed) return false;
        if (_selectedTrack == HistoryTrackType.diagnostics &&
            _categoryFilter != 'all' &&
            item.badgeLabel.toLowerCase() != _categoryFilter.toLowerCase()) {
          return false;
        }
        if (query.isNotEmpty && !item.searchableText.contains(query)) {
          return false;
        }
        return true;
      }).toList();
    });
  }

  int _countForTrack(HistoryTrackType track) =>
      _allItems.where((i) => i.track == track).length;

  List<String> _availableDiagCategories() {
    final cats = <String>{};
    for (final item in _allItems) {
      if (item.track == HistoryTrackType.diagnostics && item.badgeLabel.trim().isNotEmpty) {
        cats.add(item.badgeLabel.trim());
      }
    }
    return cats.toList();
  }

  Future<void> _exportItemPdf(
    BuildContext btnCtx,
    UnifiedHistoryItem item,
    bool isRtl,
    String lang,
  ) async {
    if (_exportingItemId != null) return;
    setState(() => _exportingItemId = item.id);

    try {
      final box = btnCtx.findRenderObject() as RenderBox?;
      final origin = box != null && box.hasSize
          ? box.localToGlobal(Offset.zero) & box.size
          : null;

      switch (item.track) {
        case HistoryTrackType.diagnostics:
          final report = item.payload as AIReportState;
          await PdfExportService.exportAndShareReport(
            report: report.toDiagnosticReportModel(isRtl: isRtl),
            isRtl: isRtl,
            langCode: lang,
            sharePositionOrigin: origin,
          );
          break;
        case HistoryTrackType.motorRewinding:
          final card = item.payload as MotorRewindingCardModel;
          await PdfExportService.exportAndShareMotorRewindingCard(
            isRtl: isRtl,
            langCode: lang,
            power: card.power,
            voltage: card.voltage,
            frequency: card.frequency,
            rpm: card.rpm,
            connectionType: card.connectionType,
            groupConnection: card.groupConnection,
            slotsCount: card.slotsCount,
            coilPitch: card.coilPitch,
            turnsCount: card.turnsCount,
            wireGauge: card.wireGauge,
            copperWeight: card.copperWeight,
            notes: card.notes,
            sharePositionOrigin: origin,
          );
          break;
        case HistoryTrackType.engineeringDesign:
          final session = item.payload as EngineeringDesignSession;
          await PdfExportService.exportAndShareEngineeringDesignReport(
            session,
            isRtl,
            langCode: lang,
            sharePositionOrigin: origin,
          );
          break;
        case HistoryTrackType.engineeringProject:
          final project = item.payload as EngineeringProjectModel;
          await PdfExportService.exportAndShareEngineeringProjectReport(
            project,
            isRtl,
            langCode: lang,
            sharePositionOrigin: origin,
          );
          break;
        case HistoryTrackType.consultation:
          final consult = item.payload as Map<String, dynamic>;
          await PdfExportService.exportAndShareConsultationReport(
            consultation: consult,
            isRtl: isRtl,
            langCode: lang,
            sharePositionOrigin: origin,
          );
          break;
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFFDC2626),
            content: Text(
              isRtl ? 'تعذر إنشاء ملف PDF: $e' : 'Failed to export PDF: $e',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _exportingItemId = null);
    }
  }

  Future<void> _openItem(UnifiedHistoryItem item, bool isRtl) async {
    switch (item.track) {
      case HistoryTrackType.diagnostics:
        final report = item.payload as AIReportState;
        ref.read(aiReportProvider.notifier).setReport(report);
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => DiagnosticReportView(
              initialReport: report.toDiagnosticReportModel(isRtl: isRtl),
            ),
          ),
        );
        break;
      case HistoryTrackType.motorRewinding:
        final card = item.payload as MotorRewindingCardModel;
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => MotorRewindingScreen(initialCardId: card.id),
          ),
        );
        break;
      case HistoryTrackType.engineeringDesign:
        final session = item.payload as EngineeringDesignSession;
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ComprehensiveDesignScreen(initialSessionId: session.id),
          ),
        );
        break;
      case HistoryTrackType.engineeringProject:
        final project = item.payload as EngineeringProjectModel;
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => EngineeringProjectsScreen(initialProjectId: project.id),
          ),
        );
        break;
      case HistoryTrackType.consultation:
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const EngineeringConsultationsScreen(initialTabIndex: 2),
          ),
        );
        break;
    }
    if (mounted) {
      _loadAllHistory();
    }
  }

  Future<void> _deleteItem(UnifiedHistoryItem item, bool isRtl) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
        child: AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          title: Text(
            isRtl ? 'حذف السجل' : 'Delete Record',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
          ),
          content: Text(
            isRtl
                ? 'هل أنت متأكد من حذف "${item.title}" من سجل ${item.track.label(true)}؟'
                : 'Are you sure you want to delete "${item.title}" from ${item.track.label(false)}?',
            style: const TextStyle(fontSize: 12),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(isRtl ? 'إلغاء' : 'Cancel', style: const TextStyle(color: Colors.grey)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(isRtl ? 'حذف' : 'Delete',
                  style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );

    if (confirm != true) return;
    final uid = _activeUid;

    switch (item.track) {
      case HistoryTrackType.diagnostics:
        await HistorySyncService.deleteReport(item.payload as AIReportState, uid: uid);
        break;
      case HistoryTrackType.motorRewinding:
        await MotorRewindingStorageService.deleteCard(item.id, uid: uid);
        break;
      case HistoryTrackType.engineeringDesign:
        await ComprehensiveDesignScreen.deleteSavedSession(item.id, uid: uid);
        break;
      case HistoryTrackType.engineeringProject:
        await ProjectStorageService.deleteProject(item.id, uid: uid);
        break;
      case HistoryTrackType.consultation:
        break;
    }

    await _loadAllHistory();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isRtl ? 'تم الحذف بنجاح' : 'Deleted successfully'),
          backgroundColor: Colors.red.shade800,
        ),
      );
    }
  }

  /// مسح سجلات المسار المحدد حالياً فقط مع رسالة تأكيد توضح اسم المسار.
  Future<void> _clearCurrentTrackHistory(bool isRtl) async {
    final trackLabel = _selectedTrack.label(isRtl);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
        child: AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          title: Text(
            isRtl ? 'مسح سجل $trackLabel' : 'Clear $trackLabel History',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
          ),
          content: Text(
            isRtl
                ? 'سيتم مسح سجلات مسار "$trackLabel" فقط ولن تتأثر بقية المسارات أو المشاريع الأخرى. هل تريد المتابعة؟'
                : 'This will clear records for "$trackLabel" only. Other tracks and projects will not be affected. Continue?',
            style: const TextStyle(fontSize: 12),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(isRtl ? 'إلغاء' : 'Cancel', style: const TextStyle(color: Colors.grey)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(
                isRtl ? 'مسح المسار' : 'Clear Track',
                style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );

    if (confirm != true) return;
    final uid = _activeUid;

    switch (_selectedTrack) {
      case HistoryTrackType.diagnostics:
        await HistorySyncService.clearAllHistory(uid: uid);
        break;
      case HistoryTrackType.motorRewinding:
        await MotorRewindingStorageService.clearCards(uid: uid);
        break;
      case HistoryTrackType.engineeringDesign:
        await ComprehensiveDesignScreen.clearSavedSessions(uid: uid);
        break;
      case HistoryTrackType.engineeringProject:
        await ProjectStorageService.clearProjects(uid: uid);
        break;
      case HistoryTrackType.consultation:
        await EngineeringConsultationsScreen.clearLocalConsultations(uid: uid);
        break;
    }

    await _loadAllHistory();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isRtl
                ? 'تم تفريغ سجل ($trackLabel) بنجاح'
                : 'Cleared ($trackLabel) history',
          ),
          backgroundColor: Colors.black87,
        ),
      );
    }
  }

  Color _getCategoryColor(String? category) {
    final cat = category?.trim().toLowerCase() ?? '';
    if (cat.contains('تكييف') || cat.contains('hvac')) return Colors.cyan.shade700;
    if (cat.contains('سيارات') || cat.contains('auto')) return Colors.red.shade700;
    if (cat.contains('صناعي') || cat.contains('industrial')) return Colors.blue.shade700;
    if (cat.contains('كهرباء') || cat.contains('electrical')) return Colors.amber.shade800;
    if (cat.contains('هيدروليك') || cat.contains('hydraulics')) return Colors.indigo.shade700;
    if (cat.contains('منزلية') || cat.contains('appliance')) return Colors.deepOrange.shade700;
    if (cat.contains('هواتف') || cat.contains('smartphone') || cat.contains('mobile')) {
      return Colors.teal.shade700;
    }
    if (cat.contains('ميكانيك') || cat.contains('mechanical')) return Colors.blueGrey.shade700;
    return _brandBlue;
  }

  IconData _getCategoryIcon(String? category) {
    final cat = category?.trim().toLowerCase() ?? '';
    if (cat.contains('تكييف') || cat.contains('hvac')) return Icons.ac_unit_rounded;
    if (cat.contains('سيارات') || cat.contains('auto')) return Icons.time_to_leave_rounded;
    if (cat.contains('صناعي') || cat.contains('industrial')) {
      return Icons.precision_manufacturing_rounded;
    }
    if (cat.contains('كهرباء') || cat.contains('electrical')) return Icons.electric_bolt_rounded;
    if (cat.contains('هيدروليك') || cat.contains('hydraulics')) return Icons.water_drop_rounded;
    if (cat.contains('منزلية') || cat.contains('appliance')) return Icons.kitchen_rounded;
    if (cat.contains('هواتف') || cat.contains('smartphone') || cat.contains('mobile')) {
      return Icons.smartphone_rounded;
    }
    if (cat.contains('ميكانيك') || cat.contains('mechanical')) {
      return Icons.settings_applications_rounded;
    }
    return Icons.settings_suggest_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final lang = locale.languageCode;
    final isRtl = isRtlLocale(locale);
    final trackCount = _countForTrack(_selectedTrack);
    final diagCategories = _availableDiagCategories();

    return Directionality(
      textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        drawer: const CustomAppDrawer(),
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
                child: const Icon(Icons.history_rounded, color: _brandBlue, size: 18),
              ),
              const SizedBox(width: 8),
              Text(
                AppTr.t(
                  lang,
                  ar: 'مركز السجل الموحد',
                  en: 'Unified History Hub',
                  ur: 'متحدہ ریکارڈ مرکز',
                  hi: 'एकीकृत इतिहास केंद्र',
                ),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  color: _brandBlue,
                ),
              ),
            ],
          ),
          actions: [
            if (trackCount > 0)
              TextButton.icon(
                onPressed: () => _clearCurrentTrackHistory(isRtl),
                icon: const Icon(Icons.delete_sweep_rounded, size: 18, color: Colors.red),
                label: Text(
                  AppTr.t(lang, ar: 'مسح السجل', en: 'Clear', ur: 'ریکارڈ صاف کریں', hi: 'साफ़ करें'),
                  style: const TextStyle(
                    color: Colors.red,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // بطاقة الهوية والإحصاء السريع بتدرج #0F75BC -> #1988D8
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
                        const Icon(Icons.folder_copy_rounded, color: Colors.white, size: 22),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _selectedTrack.label(isRtl, langCode: lang),
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                AppTr.t(
                                  lang,
                                  ar: 'إجمالي السجلات في هذا المسار: $trackCount',
                                  en: 'Total records in this track: $trackCount',
                                  ur: 'اس ٹریک میں کل ریکارڈز: $trackCount',
                                  hi: 'इस ट्रैक में कुल रिकॉर्ड: $trackCount',
                                ),
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFFE0F2FE),
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: _loadAllHistory,
                          tooltip: isRtl ? 'تحديث' : 'Refresh',
                          icon: const Icon(Icons.refresh_rounded, color: Colors.white, size: 20),
                        ),
                      ],
                    ),
                  ),

                  // شريط اختيار المسار (المسارات الخمسة)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: HistoryTrackType.values.map((track) {
                        final selected = track == _selectedTrack;
                        final count = _countForTrack(track);
                        return ChoiceChip(
                          selected: selected,
                          selectedColor: _brandBlue,
                          backgroundColor: Colors.white,
                          side: BorderSide(
                            color: selected ? _brandBlue : const Color(0xFFE2E8F0),
                          ),
                          avatar: Icon(
                            track.icon,
                            size: 15,
                            color: selected ? Colors.white : track.accentColor,
                          ),
                          label: Text(
                            '${track.label(isRtl, langCode: lang)} ($count)',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: selected ? Colors.white : const Color(0xFF1E293B),
                            ),
                          ),
                          onSelected: (_) {
                            setState(() {
                              _selectedTrack = track;
                              _categoryFilter = 'all';
                              _statusFilter = 'all';
                            });
                            _applyFilters();
                          },
                        );
                      }).toList(),
                    ),
                  ),

                  // شريط البحث والفلاتر السريعة
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                    child: Column(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: TextField(
                            controller: _searchController,
                            onChanged: (_) => _applyFilters(),
                            style: const TextStyle(fontSize: 13),
                            textAlign: isRtl ? TextAlign.right : TextAlign.left,
                            decoration: InputDecoration(
                              hintText: AppTr.t(
                                lang,
                                ar: 'ابحث بالاسم، القسم، أو الكود المرجعي...',
                                en: 'Search by name, category, or ref code...',
                                ur: 'نام، شعبہ یا ریفرنس کوڈ سے تلاش کریں...',
                                hi: 'नाम, श्रेणी या संदर्भ कोड से खोजें...',
                              ),
                              hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11.5),
                              border: InputBorder.none,
                              prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF94A3B8), size: 18),
                              suffixIcon: _searchController.text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.clear, size: 16, color: Color(0xFF94A3B8)),
                                      onPressed: () {
                                        _searchController.clear();
                                        _applyFilters();
                                      },
                                    )
                                  : null,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 34,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: [
                              _buildQuickFilterChip(
                                label: AppTr.t(lang, ar: 'الكل', en: 'All', ur: 'سب', hi: 'सभी'),
                                selected: _statusFilter == 'all',
                                onTap: () {
                                  _statusFilter = 'all';
                                  _applyFilters();
                                },
                              ),
                              _buildQuickFilterChip(
                                label: AppTr.t(lang, ar: 'مكتمل / محلول', en: 'Completed / Solved', ur: 'مکمل / حل شدہ', hi: 'पूर्ण / हल'),
                                selected: _statusFilter == 'solved',
                                onTap: () {
                                  _statusFilter = 'solved';
                                  _applyFilters();
                                },
                              ),
                              _buildQuickFilterChip(
                                label: AppTr.t(lang, ar: 'قيد المتابعة', en: 'In Progress', ur: 'زیرِ التواء', hi: 'प्रगति में'),
                                selected: _statusFilter == 'open',
                                onTap: () {
                                  _statusFilter = 'open';
                                  _applyFilters();
                                },
                              ),
                              if (_selectedTrack == HistoryTrackType.diagnostics &&
                                  diagCategories.length > 1)
                                ...diagCategories.map(
                                  (cat) => _buildQuickFilterChip(
                                    label: cat,
                                    selected: _categoryFilter == cat,
                                    onTap: () {
                                      _categoryFilter = _categoryFilter == cat ? 'all' : cat;
                                      _applyFilters();
                                    },
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // قائمة النتائج
                  Expanded(
                    child: _isLoading
                        ? const Center(child: CircularProgressIndicator(color: _brandBlue))
                        : _filteredItems.isEmpty
                            ? _buildEmptyState(isRtl)
                            : RefreshIndicator(
                                color: _brandBlue,
                                onRefresh: _loadAllHistory,
                                child: ListView.builder(
                                  itemCount: _filteredItems.length,
                                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                                  itemBuilder: (context, index) =>
                                      _buildHistoryCard(_filteredItems[index], isRtl, lang),
                                ),
                              ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQuickFilterChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 6),
      child: FilterChip(
        selected: selected,
        onSelected: (_) => onTap(),
        selectedColor: _brandBlue.withValues(alpha: 0.14),
        backgroundColor: Colors.white,
        side: BorderSide(color: selected ? _brandBlue : const Color(0xFFE2E8F0)),
        label: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.bold : FontWeight.w500,
            color: selected ? _brandBlue : const Color(0xFF475569),
          ),
        ),
        visualDensity: VisualDensity.compact,
      ),
    );
  }

  Widget _buildEmptyState(bool isRtl) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: 34,
              backgroundColor: const Color(0xFFE2E8F0),
              child: Icon(_selectedTrack.icon, size: 32, color: _brandBlue),
            ),
            const SizedBox(height: 14),
            Text(
              isRtl
                  ? 'لا توجد سجلات في ${_selectedTrack.label(true)}'
                  : 'No records in ${_selectedTrack.label(false)}',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1E293B),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              isRtl
                  ? 'سيتم حفظ تقاريرك وجلساتك تلقائياً هنا للرجوع إليها أو تصديرها PDF في أي وقت.'
                  : 'Your reports and sessions will appear here for quick access and PDF export.',
              style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B), height: 1.5),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryCard(UnifiedHistoryItem item, bool isRtl, String lang) {
    final bool isDiag = item.track == HistoryTrackType.diagnostics;
    final Color badgeColor = isDiag ? _getCategoryColor(item.badgeLabel) : item.track.accentColor;
    final IconData badgeIcon = isDiag ? _getCategoryIcon(item.badgeLabel) : item.track.icon;
    final bool isExporting = _exportingItemId == item.id;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _openItem(item, isRtl),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(badgeIcon, size: 13, color: badgeColor),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              item.badgeLabel,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                                color: badgeColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        item.dateStr,
                        style: const TextStyle(fontSize: 10, color: Color(0xFF94A3B8)),
                      ),
                      if (item.track != HistoryTrackType.consultation) ...[
                        const SizedBox(width: 4),
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon: const Icon(Icons.delete_outline_rounded, size: 17, color: Colors.red),
                          onPressed: () => _deleteItem(item, isRtl),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                item.title,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E293B),
                ),
              ),
              if (item.subtitle.trim().isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  item.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, color: Color(0xFF475569)),
                ),
              ],
              const SizedBox(height: 10),
              const Divider(color: Color(0xFFF1F5F9), height: 1),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: item.isSolvedOrClosed
                          ? const Color(0xFF059669).withValues(alpha: 0.1)
                          : const Color(0xFFD97706).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      item.isSolvedOrClosed
                          ? (isRtl ? 'مكتمل / محلول' : 'Completed')
                          : (isRtl ? 'قيد المتابعة' : 'In Progress'),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: item.isSolvedOrClosed
                            ? const Color(0xFF059669)
                            : const Color(0xFFD97706),
                      ),
                    ),
                  ),
                  Builder(
                    builder: (btnCtx) => TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: isExporting ? null : () => _exportItemPdf(btnCtx, item, isRtl, lang),
                      icon: isExporting
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2, color: _brandBlue),
                            )
                          : const Icon(Icons.picture_as_pdf_rounded, size: 16, color: _brandBlue),
                      label: Text(
                        isRtl ? 'تصدير PDF' : 'Export PDF',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: _brandBlue,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
