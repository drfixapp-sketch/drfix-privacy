import 'dart:convert';

class DesignCalcEntry {
  final String id;
  final String calculatorName;
  final String inputsSummary;
  final String formulaAndAssumptions;
  final String resultSummary;
  final String createdAt;

  const DesignCalcEntry({
    required this.id,
    required this.calculatorName,
    required this.inputsSummary,
    required this.formulaAndAssumptions,
    required this.resultSummary,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'calculatorName': calculatorName,
        'inputsSummary': inputsSummary,
        'formulaAndAssumptions': formulaAndAssumptions,
        'resultSummary': resultSummary,
        'createdAt': createdAt,
      };

  factory DesignCalcEntry.fromJson(Map<String, dynamic> json) => DesignCalcEntry(
        id: json['id']?.toString() ?? '',
        calculatorName: json['calculatorName']?.toString() ?? '',
        inputsSummary: json['inputsSummary']?.toString() ?? '',
        formulaAndAssumptions: json['formulaAndAssumptions']?.toString() ?? '',
        resultSummary: json['resultSummary']?.toString() ?? '',
        createdAt: json['createdAt']?.toString() ?? '',
      );
}

class EngineeringDesignSession {
  final String id;
  final String disciplineId;
  final String subTemplateTitle;
  final String projectName;
  final String designerName;
  final String version;
  final String designBrief;
  final List<DesignCalcEntry> calculatorResults;
  final String aiDesignMemo;
  final String notes;
  final String updatedAt;

  const EngineeringDesignSession({
    required this.id,
    this.disciplineId = 'electrical',
    this.subTemplateTitle = '',
    this.projectName = '',
    this.designerName = '',
    this.version = 'v1.0',
    this.designBrief = '',
    this.calculatorResults = const [],
    this.aiDesignMemo = '',
    this.notes = '',
    required this.updatedAt,
  });

  EngineeringDesignSession copyWith({
    String? disciplineId,
    String? subTemplateTitle,
    String? projectName,
    String? designerName,
    String? version,
    String? designBrief,
    List<DesignCalcEntry>? calculatorResults,
    String? aiDesignMemo,
    String? notes,
    String? updatedAt,
  }) {
    return EngineeringDesignSession(
      id: id,
      disciplineId: disciplineId ?? this.disciplineId,
      subTemplateTitle: subTemplateTitle ?? this.subTemplateTitle,
      projectName: projectName ?? this.projectName,
      designerName: designerName ?? this.designerName,
      version: version ?? this.version,
      designBrief: designBrief ?? this.designBrief,
      calculatorResults: calculatorResults ?? this.calculatorResults,
      aiDesignMemo: aiDesignMemo ?? this.aiDesignMemo,
      notes: notes ?? this.notes,
      updatedAt: updatedAt ?? DateTime.now().toIso8601String(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'disciplineId': disciplineId,
        'subTemplateTitle': subTemplateTitle,
        'projectName': projectName,
        'designerName': designerName,
        'version': version,
        'designBrief': designBrief,
        'calculatorResults': calculatorResults.map((e) => e.toJson()).toList(),
        'aiDesignMemo': aiDesignMemo,
        'notes': notes,
        'updatedAt': updatedAt,
      };

  factory EngineeringDesignSession.fromJson(Map<String, dynamic> json) =>
      EngineeringDesignSession(
        id: json['id']?.toString() ??
            'DSN_${DateTime.now().millisecondsSinceEpoch}',
        disciplineId: json['disciplineId']?.toString() ?? 'electrical',
        subTemplateTitle: json['subTemplateTitle']?.toString() ?? '',
        projectName: json['projectName']?.toString() ?? '',
        designerName: json['designerName']?.toString() ?? '',
        version: json['version']?.toString() ?? 'v1.0',
        designBrief: json['designBrief']?.toString() ?? '',
        calculatorResults: (json['calculatorResults'] as List<dynamic>? ?? [])
            .map((e) =>
                DesignCalcEntry.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        aiDesignMemo: json['aiDesignMemo']?.toString() ?? '',
        notes: json['notes']?.toString() ?? '',
        updatedAt:
            json['updatedAt']?.toString() ?? DateTime.now().toIso8601String(),
      );

  factory EngineeringDesignSession.createDefault({String name = ''}) =>
      EngineeringDesignSession(
        id: 'DSN_${DateTime.now().millisecondsSinceEpoch}',
        projectName: name,
        updatedAt: DateTime.now().toIso8601String(),
      );

  static String encodeList(List<EngineeringDesignSession> sessions) =>
      jsonEncode(sessions.map((s) => s.toJson()).toList());

  static List<EngineeringDesignSession> decodeList(String raw) {
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => EngineeringDesignSession.fromJson(
            Map<String, dynamic>.from(e as Map)))
        .toList();
  }
}
