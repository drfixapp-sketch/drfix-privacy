import 'package:flutter/material.dart';
import 'package:dr_fix/core/localization/app_translations.dart';

enum HistoryTrackType {
  diagnostics,
  motorRewinding,
  engineeringDesign,
  engineeringProject,
  consultation,
}

extension HistoryTrackTypeX on HistoryTrackType {
  String label(bool isRtl, {String? langCode}) {
    final code = langCode ?? (isRtl ? 'ar' : 'en');
    switch (this) {
      case HistoryTrackType.diagnostics:
        return AppTr.t(code, ar: 'الصيانة والتشخيص', en: 'Diagnostics', ur: 'دیکھ بھال اور تشخیص', hi: 'रखरखाव और निदान');
      case HistoryTrackType.motorRewinding:
        return AppTr.t(code, ar: 'لف المحركات', en: 'Motor Rewinding', ur: 'موٹر ریوائنڈنگ', hi: 'मोटर रिवाइंडिंग');
      case HistoryTrackType.engineeringDesign:
        return AppTr.t(code, ar: 'التصميم الشامل', en: 'Engineering Design', ur: 'انجینئرنگ ڈیزائن', hi: 'इंजीनियरिंग डिज़ाइन');
      case HistoryTrackType.engineeringProject:
        return AppTr.t(code, ar: 'المشاريع الهندسية', en: 'Projects', ur: 'پروجیکٹس', hi: 'प्रोजेक्ट्स');
      case HistoryTrackType.consultation:
        return AppTr.t(code, ar: 'الاستشارات', en: 'Consultations', ur: 'مشاورت', hi: 'परामर्श');
    }
  }

  IconData get icon {
    switch (this) {
      case HistoryTrackType.diagnostics:
        return Icons.home_repair_service_rounded;
      case HistoryTrackType.motorRewinding:
        return Icons.settings_suggest_rounded;
      case HistoryTrackType.engineeringDesign:
        return Icons.architecture_rounded;
      case HistoryTrackType.engineeringProject:
        return Icons.precision_manufacturing_rounded;
      case HistoryTrackType.consultation:
        return Icons.support_agent_rounded;
    }
  }

  Color get accentColor {
    switch (this) {
      case HistoryTrackType.diagnostics:
        return const Color(0xFF0F75BC);
      case HistoryTrackType.motorRewinding:
        return const Color(0xFF0284C7);
      case HistoryTrackType.engineeringDesign:
        return const Color(0xFF7C3AED);
      case HistoryTrackType.engineeringProject:
        return const Color(0xFF4F46E5);
      case HistoryTrackType.consultation:
        return const Color(0xFF059669);
    }
  }
}

class UnifiedHistoryItem {
  final String id;
  final HistoryTrackType track;
  final String title;
  final String subtitle;
  final String badgeLabel;
  final String dateStr;
  final DateTime sortDate;
  final bool isSolvedOrClosed;
  final String searchableText;
  final Object payload;

  const UnifiedHistoryItem({
    required this.id,
    required this.track,
    required this.title,
    required this.subtitle,
    required this.badgeLabel,
    required this.dateStr,
    required this.sortDate,
    required this.isSolvedOrClosed,
    required this.searchableText,
    required this.payload,
  });
}
