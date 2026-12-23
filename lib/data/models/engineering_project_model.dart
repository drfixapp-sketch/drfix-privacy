import 'dart:convert';

enum ProjectSector {
  industrial,
  commercial,
  residential,
  infrastructure,
  custom,
}

extension ProjectSectorX on ProjectSector {
  String get key => name;

  String label(bool isRtl) {
    switch (this) {
      case ProjectSector.industrial:
        return isRtl ? 'صناعي' : 'Industrial';
      case ProjectSector.commercial:
        return isRtl ? 'تجاري' : 'Commercial';
      case ProjectSector.residential:
        return isRtl ? 'سكني ومنزلي' : 'Residential & Home';
      case ProjectSector.infrastructure:
        return isRtl ? 'بنية تحتية وطاقة ومياه' : 'Infrastructure, Power & Water';
      case ProjectSector.custom:
        return isRtl ? 'مشروع مخصص' : 'Custom Project';
    }
  }

  static ProjectSector fromKey(String? raw) {
    return ProjectSector.values.firstWhere(
      (s) => s.name == raw,
      orElse: () => ProjectSector.industrial,
    );
  }
}

class BoqItem {
  final String id;
  final String name;
  final double quantity;
  final String unit;
  final String specification;
  final String notes;

  const BoqItem({
    required this.id,
    required this.name,
    required this.quantity,
    required this.unit,
    this.specification = '',
    this.notes = '',
  });

  BoqItem copyWith({
    String? id,
    String? name,
    double? quantity,
    String? unit,
    String? specification,
    String? notes,
  }) {
    return BoqItem(
      id: id ?? this.id,
      name: name ?? this.name,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      specification: specification ?? this.specification,
      notes: notes ?? this.notes,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'quantity': quantity,
        'unit': unit,
        'specification': specification,
        'notes': notes,
      };

  factory BoqItem.fromJson(Map<String, dynamic> json) => BoqItem(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        quantity: (json['quantity'] as num?)?.toDouble() ?? 1.0,
        unit: json['unit']?.toString() ?? 'pcs',
        specification: json['specification']?.toString() ?? '',
        notes: json['notes']?.toString() ?? '',
      );
}

enum ChecklistStage {
  preparation,
  execution,
  commissioning,
}

extension ChecklistStageX on ChecklistStage {
  String label(bool isRtl) {
    switch (this) {
      case ChecklistStage.preparation:
        return isRtl ? '1. التجهيز والبدء' : '1. Preparation & Mobilization';
      case ChecklistStage.execution:
        return isRtl ? '2. التنفيذ والاختبارات الفنية' : '2. Execution & Technical Tests';
      case ChecklistStage.commissioning:
        return isRtl ? '3. التشغيل التجريبي والتسليم' : '3. Commissioning & Handover';
    }
  }

  static ChecklistStage fromKey(String? raw) {
    return ChecklistStage.values.firstWhere(
      (s) => s.name == raw,
      orElse: () => ChecklistStage.preparation,
    );
  }
}

enum ChecklistStatus {
  pending,
  pass,
  fail,
  na,
}

extension ChecklistStatusX on ChecklistStatus {
  String label(bool isRtl) {
    switch (this) {
      case ChecklistStatus.pending:
        return isRtl ? 'قيد الانتظار' : 'Pending';
      case ChecklistStatus.pass:
        return isRtl ? 'مطابق (Pass)' : 'Pass';
      case ChecklistStatus.fail:
        return isRtl ? 'غير مطابق (Fail)' : 'Fail';
      case ChecklistStatus.na:
        return isRtl ? 'غير منطبق (N/A)' : 'N/A';
    }
  }

  String shortCode() {
    switch (this) {
      case ChecklistStatus.pending:
        return 'PENDING';
      case ChecklistStatus.pass:
        return 'PASS';
      case ChecklistStatus.fail:
        return 'FAIL';
      case ChecklistStatus.na:
        return 'N/A';
    }
  }

  static ChecklistStatus fromKey(String? raw) {
    return ChecklistStatus.values.firstWhere(
      (s) => s.name == raw,
      orElse: () => ChecklistStatus.pending,
    );
  }
}

class ProjectChecklistItem {
  final String id;
  final ChecklistStage stage;
  final String titleAr;
  final String titleEn;
  final ChecklistStatus status;
  final String inspectorNote;
  final String checkedAt;

  const ProjectChecklistItem({
    required this.id,
    required this.stage,
    required this.titleAr,
    required this.titleEn,
    this.status = ChecklistStatus.pending,
    this.inspectorNote = '',
    this.checkedAt = '',
  });

  bool get isCompleted =>
      status == ChecklistStatus.pass || status == ChecklistStatus.na;

  String title(bool isRtl) => isRtl ? titleAr : titleEn;

  ProjectChecklistItem copyWith({
    ChecklistStatus? status,
    String? inspectorNote,
    String? checkedAt,
  }) =>
      ProjectChecklistItem(
        id: id,
        stage: stage,
        titleAr: titleAr,
        titleEn: titleEn,
        status: status ?? this.status,
        inspectorNote: inspectorNote ?? this.inspectorNote,
        checkedAt: checkedAt ?? this.checkedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'stage': stage.name,
        'titleAr': titleAr,
        'titleEn': titleEn,
        'status': status.name,
        'inspectorNote': inspectorNote,
        'checkedAt': checkedAt,
        'isCompleted': isCompleted,
      };

  factory ProjectChecklistItem.fromJson(Map<String, dynamic> json) {
    ChecklistStatus parsedStatus;
    if (json['status'] != null) {
      parsedStatus = ChecklistStatusX.fromKey(json['status']?.toString());
    } else {
      parsedStatus = json['isCompleted'] == true
          ? ChecklistStatus.pass
          : ChecklistStatus.pending;
    }
    return ProjectChecklistItem(
      id: json['id']?.toString() ?? '',
      stage: ChecklistStageX.fromKey(json['stage']?.toString()),
      titleAr: json['titleAr']?.toString() ?? '',
      titleEn: json['titleEn']?.toString() ?? '',
      status: parsedStatus,
      inspectorNote: json['inspectorNote']?.toString() ?? '',
      checkedAt: json['checkedAt']?.toString() ?? '',
    );
  }
}

enum PunchStatus { open, inProgress, closed }

enum PunchPriority { low, medium, high }

extension PunchStatusX on PunchStatus {
  String label(bool isRtl) {
    switch (this) {
      case PunchStatus.open:
        return isRtl ? 'مفتوح' : 'Open';
      case PunchStatus.inProgress:
        return isRtl ? 'قيد المعالجة' : 'In Progress';
      case PunchStatus.closed:
        return isRtl ? 'مغلق' : 'Closed';
    }
  }

  static PunchStatus fromKey(String? raw) {
    return PunchStatus.values.firstWhere(
      (s) => s.name == raw,
      orElse: () => PunchStatus.open,
    );
  }
}

extension PunchPriorityX on PunchPriority {
  String label(bool isRtl) {
    switch (this) {
      case PunchPriority.low:
        return isRtl ? 'منخفضة' : 'Low';
      case PunchPriority.medium:
        return isRtl ? 'متوسطة' : 'Medium';
      case PunchPriority.high:
        return isRtl ? 'عالية' : 'High';
    }
  }

  static PunchPriority fromKey(String? raw) {
    return PunchPriority.values.firstWhere(
      (p) => p.name == raw,
      orElse: () => PunchPriority.medium,
    );
  }
}

class PunchListItem {
  final String id;
  final String description;
  final String assignee;
  final PunchPriority priority;
  final String dueDate;
  final PunchStatus status;
  final String? imageBase64;

  const PunchListItem({
    required this.id,
    required this.description,
    this.assignee = '',
    this.priority = PunchPriority.medium,
    this.dueDate = '',
    this.status = PunchStatus.open,
    this.imageBase64,
  });

  PunchListItem copyWith({
    String? description,
    String? assignee,
    PunchPriority? priority,
    String? dueDate,
    PunchStatus? status,
    String? imageBase64,
  }) {
    return PunchListItem(
      id: id,
      description: description ?? this.description,
      assignee: assignee ?? this.assignee,
      priority: priority ?? this.priority,
      dueDate: dueDate ?? this.dueDate,
      status: status ?? this.status,
      imageBase64: imageBase64 ?? this.imageBase64,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'description': description,
        'assignee': assignee,
        'priority': priority.name,
        'dueDate': dueDate,
        'status': status.name,
        'imageBase64': imageBase64,
      };

  factory PunchListItem.fromJson(Map<String, dynamic> json) => PunchListItem(
        id: json['id']?.toString() ?? '',
        description: json['description']?.toString() ?? '',
        assignee: json['assignee']?.toString() ?? '',
        priority: PunchPriorityX.fromKey(json['priority']?.toString()),
        dueDate: json['dueDate']?.toString() ?? '',
        status: PunchStatusX.fromKey(json['status']?.toString()),
        imageBase64: json['imageBase64']?.toString(),
      );
}

class EngineeringProjectModel {
  final String id;
  final ProjectSector sector;
  final String name;
  final String location;
  final String leadEngineer;
  final String version;
  final String updatedAt;

  // Tab 2: Study & BOQ
  final String aiStudyText;
  final List<BoqItem> boqItems;

  // Tab 3: Budget & Timeline
  final double materialsCost;
  final double laborCost;
  final double equipmentCost;
  final double contingencyPercent;
  final String currency;
  final double dailyHours;
  final int weeklyDays;
  final int teamSize;
  final double totalManHours;
  final int estimatedDays;
  final int actualDays;

  // Tab 4: Checklists & Punch List
  final List<ProjectChecklistItem> checklists;
  final List<PunchListItem> punchList;

  const EngineeringProjectModel({
    required this.id,
    this.sector = ProjectSector.industrial,
    this.name = '',
    this.location = '',
    this.leadEngineer = '',
    this.version = 'v1.0',
    required this.updatedAt,
    this.aiStudyText = '',
    this.boqItems = const [],
    this.materialsCost = 0,
    this.laborCost = 0,
    this.equipmentCost = 0,
    this.contingencyPercent = 10,
    this.currency = 'SAR',
    this.dailyHours = 8,
    this.weeklyDays = 6,
    this.teamSize = 4,
    this.totalManHours = 448,
    this.estimatedDays = 14,
    this.actualDays = 0,
    this.checklists = const [],
    this.punchList = const [],
  });

  double get subtotalCost => materialsCost + laborCost + equipmentCost;

  double get contingencyAmount => subtotalCost * (contingencyPercent / 100.0);

  double get totalBudget => subtotalCost + contingencyAmount;

  /// حساب نسبة الإنجاز الحقيقية:
  /// 10% بيانات المشروع + 30% الدراسة وجدول الكميات (BOQ) + 20% الميزانية والمدة + 40% قوائم الفحص وإغلاق Punch List
  double calculateProgress() {
    double score = 0.0;

    // 1. Project Setup (10%)
    int setupFilled = 0;
    if (name.trim().isNotEmpty) setupFilled++;
    if (location.trim().isNotEmpty) setupFilled++;
    if (leadEngineer.trim().isNotEmpty) setupFilled++;
    score += (setupFilled / 3.0) * 0.10;

    // 2. Study & BOQ (30%)
    final bool hasStudy = aiStudyText.trim().isNotEmpty;
    final bool hasBoq = boqItems.isNotEmpty;
    if (hasStudy && hasBoq) {
      score += 0.30;
    } else if (hasStudy || hasBoq) {
      score += 0.18;
    }

    // 3. Budget & Timeline (20%)
    final bool hasBudget = subtotalCost > 0;
    final bool hasTimeline = estimatedDays > 0;
    if (hasBudget && hasTimeline) {
      score += 0.20;
    } else if (hasBudget || hasTimeline) {
      score += 0.10;
    }

    // 4. Execution Checklists & Punch List closure (40%)
    double checklistRatio = 0.0;
    if (checklists.isNotEmpty) {
      final done = checklists.where((c) => c.isCompleted).length;
      checklistRatio = done / checklists.length;
    }

    double punchRatio = 1.0;
    if (punchList.isNotEmpty) {
      final closed = punchList.where((p) => p.status == PunchStatus.closed).length;
      punchRatio = closed / punchList.length;
    }

    final double effectivePunch = punchList.isEmpty ? checklistRatio : punchRatio;
    score += (checklistRatio * 0.30) + (effectivePunch * 0.10);

    return score.clamp(0.0, 1.0);
  }

  EngineeringProjectModel copyWith({
    ProjectSector? sector,
    String? name,
    String? location,
    String? leadEngineer,
    String? version,
    String? updatedAt,
    String? aiStudyText,
    List<BoqItem>? boqItems,
    double? materialsCost,
    double? laborCost,
    double? equipmentCost,
    double? contingencyPercent,
    String? currency,
    double? dailyHours,
    int? weeklyDays,
    int? teamSize,
    double? totalManHours,
    int? estimatedDays,
    int? actualDays,
    List<ProjectChecklistItem>? checklists,
    List<PunchListItem>? punchList,
  }) {
    return EngineeringProjectModel(
      id: id,
      sector: sector ?? this.sector,
      name: name ?? this.name,
      location: location ?? this.location,
      leadEngineer: leadEngineer ?? this.leadEngineer,
      version: version ?? this.version,
      updatedAt: updatedAt ?? DateTime.now().toIso8601String(),
      aiStudyText: aiStudyText ?? this.aiStudyText,
      boqItems: boqItems ?? this.boqItems,
      materialsCost: materialsCost ?? this.materialsCost,
      laborCost: laborCost ?? this.laborCost,
      equipmentCost: equipmentCost ?? this.equipmentCost,
      contingencyPercent: contingencyPercent ?? this.contingencyPercent,
      currency: currency ?? this.currency,
      dailyHours: dailyHours ?? this.dailyHours,
      weeklyDays: weeklyDays ?? this.weeklyDays,
      teamSize: teamSize ?? this.teamSize,
      totalManHours: totalManHours ?? this.totalManHours,
      estimatedDays: estimatedDays ?? this.estimatedDays,
      actualDays: actualDays ?? this.actualDays,
      checklists: checklists ?? this.checklists,
      punchList: punchList ?? this.punchList,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'sector': sector.key,
        'name': name,
        'location': location,
        'leadEngineer': leadEngineer,
        'version': version,
        'updatedAt': updatedAt,
        'aiStudyText': aiStudyText,
        'boqItems': boqItems.map((e) => e.toJson()).toList(),
        'materialsCost': materialsCost,
        'laborCost': laborCost,
        'equipmentCost': equipmentCost,
        'contingencyPercent': contingencyPercent,
        'currency': currency,
        'dailyHours': dailyHours,
        'weeklyDays': weeklyDays,
        'teamSize': teamSize,
        'totalManHours': totalManHours,
        'estimatedDays': estimatedDays,
        'actualDays': actualDays,
        'checklists': checklists.map((e) => e.toJson()).toList(),
        'punchList': punchList.map((e) => e.toJson()).toList(),
      };

  factory EngineeringProjectModel.fromJson(Map<String, dynamic> json) {
    final sector = ProjectSectorX.fromKey(json['sector']?.toString());
    final rawChecklists = json['checklists'] as List<dynamic>?;
    return EngineeringProjectModel(
      id: json['id']?.toString() ?? DateTime.now().millisecondsSinceEpoch.toString(),
      sector: sector,
      name: json['name']?.toString() ?? '',
      location: json['location']?.toString() ?? '',
      leadEngineer: json['leadEngineer']?.toString() ?? '',
      version: json['version']?.toString() ?? 'v1.0',
      updatedAt: json['updatedAt']?.toString() ?? DateTime.now().toIso8601String(),
      aiStudyText: json['aiStudyText']?.toString() ?? '',
      boqItems: (json['boqItems'] as List<dynamic>? ?? [])
          .map((e) => BoqItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      materialsCost: (json['materialsCost'] as num?)?.toDouble() ?? 0,
      laborCost: (json['laborCost'] as num?)?.toDouble() ?? 0,
      equipmentCost: (json['equipmentCost'] as num?)?.toDouble() ?? 0,
      contingencyPercent: (json['contingencyPercent'] as num?)?.toDouble() ?? 10,
      currency: json['currency']?.toString() ?? 'SAR',
      dailyHours: (json['dailyHours'] as num?)?.toDouble() ?? 8,
      weeklyDays: (json['weeklyDays'] as num?)?.toInt() ?? 6,
      teamSize: (json['teamSize'] as num?)?.toInt() ?? 4,
      totalManHours: (json['totalManHours'] as num?)?.toDouble() ?? 448,
      estimatedDays: (json['estimatedDays'] as num?)?.toInt() ?? 14,
      actualDays: (json['actualDays'] as num?)?.toInt() ?? 0,
      checklists: rawChecklists != null
          ? rawChecklists
              .map((e) =>
                  ProjectChecklistItem.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList()
          : defaultChecklistsForSector(sector),
      punchList: (json['punchList'] as List<dynamic>? ?? [])
          .map((e) => PunchListItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }

  factory EngineeringProjectModel.createDefault({
    ProjectSector sector = ProjectSector.industrial,
    String name = '',
  }) {
    return EngineeringProjectModel(
      id: 'PRJ_${DateTime.now().millisecondsSinceEpoch}',
      sector: sector,
      name: name,
      updatedAt: DateTime.now().toIso8601String(),
      checklists: defaultChecklistsForSector(sector),
    );
  }

  static String encodeList(List<EngineeringProjectModel> projects) =>
      jsonEncode(projects.map((p) => p.toJson()).toList());

  static List<EngineeringProjectModel> decodeList(String raw) {
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) =>
            EngineeringProjectModel.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  /// قوائم تحقق افتراضية ذكية تتكيف مع القطاع المختار
  static List<ProjectChecklistItem> defaultChecklistsForSector(
    ProjectSector sector,
  ) {
    switch (sector) {
      case ProjectSector.industrial:
        return const [
          ProjectChecklistItem(
            id: 'ind_1',
            stage: ChecklistStage.preparation,
            titleAr: 'مراجعة مخططات القوى والتحكم (SLD) وتوفر القواطع',
            titleEn: 'Review power & control SLD diagrams and breaker ratings',
          ),
          ProjectChecklistItem(
            id: 'ind_2',
            stage: ChecklistStage.preparation,
            titleAr: 'تجهيز إجراءات العزل الآمن (LOTO) ومعدات السلامة',
            titleEn: 'Prepare Lockout/Tagout (LOTO) & PPE safety setup',
          ),
          ProjectChecklistItem(
            id: 'ind_3',
            stage: ChecklistStage.execution,
            titleAr: 'تركيب اللوحات الكهربائية وتمديد الكابلات والتأريض',
            titleEn: 'Install panels, cable routing, and earthing verification',
          ),
          ProjectChecklistItem(
            id: 'ind_4',
            stage: ChecklistStage.execution,
            titleAr: 'اختبار مقاومة العزل (Megger) وربط حساسات الحماية',
            titleEn: 'Insulation resistance (Megger) test & protection interlocks',
          ),
          ProjectChecklistItem(
            id: 'ind_5',
            stage: ChecklistStage.commissioning,
            titleAr: 'التشغيل التجريبي بدون حمل ثم بالحمل الكامل وقياس التيار',
            titleEn: 'No-load & full-load trial run with current logging',
          ),
          ProjectChecklistItem(
            id: 'ind_6',
            stage: ChecklistStage.commissioning,
            titleAr: 'تسليم مخططات As-Built وتدريب فريق التشغيل',
            titleEn: 'Handover As-Built drawings & operator training',
          ),
        ];
      case ProjectSector.commercial:
        return const [
          ProjectChecklistItem(
            id: 'com_1',
            stage: ChecklistStage.preparation,
            titleAr: 'معاينة الموقع وحساب الأحمال الكهربائية والتكييف (HVAC)',
            titleEn: 'Site survey & electrical/HVAC load calculation',
          ),
          ProjectChecklistItem(
            id: 'com_2',
            stage: ChecklistStage.preparation,
            titleAr: 'اعتماد عينات المواد وأجهزة الإنارة والتهوية',
            titleEn: 'Approve material submittals, lighting & ventilation units',
          ),
          ProjectChecklistItem(
            id: 'com_3',
            stage: ChecklistStage.execution,
            titleAr: 'تنفيذ التمديدات المخفية ومجاري الهواء واختبار التسريب',
            titleEn: 'Rough-in conduits, ducting & pressure/leak testing',
          ),
          ProjectChecklistItem(
            id: 'com_4',
            stage: ChecklistStage.execution,
            titleAr: 'تركيب أنظمة الإنذار والمراقبة واللوحات الفرعية',
            titleEn: 'Install fire alarm, CCTV & sub-distribution boards',
          ),
          ProjectChecklistItem(
            id: 'com_5',
            stage: ChecklistStage.commissioning,
            titleAr: 'موازنة تدفق الهواء (TAB) واختبار إنارة الطوارئ',
            titleEn: 'Air balancing (TAB) & emergency lighting verification',
          ),
          ProjectChecklistItem(
            id: 'com_6',
            stage: ChecklistStage.commissioning,
            titleAr: 'إغلاق الملاحظات وتوقيع محضر الاستلام الابتدائي',
            titleEn: 'Close punch items & sign preliminary handover',
          ),
        ];
      case ProjectSector.residential:
        return const [
          ProjectChecklistItem(
            id: 'res_1',
            stage: ChecklistStage.preparation,
            titleAr: 'تحديد نقاط الكهرباء والسباكة والتكييف حسب المخطط',
            titleEn: 'Mark electrical, plumbing & AC points per layout',
          ),
          ProjectChecklistItem(
            id: 'res_2',
            stage: ChecklistStage.preparation,
            titleAr: 'تأمين التوصيلات والكابلات والأنابيب المعتمدة',
            titleEn: 'Procure certified cables, pipes & accessories',
          ),
          ProjectChecklistItem(
            id: 'res_3',
            stage: ChecklistStage.execution,
            titleAr: 'فحص ضغط شبكات المياه والصرف قبل التغطية',
            titleEn: 'Hydrostatic pressure test for water & drainage lines',
          ),
          ProjectChecklistItem(
            id: 'res_4',
            stage: ChecklistStage.execution,
            titleAr: 'تركيب قواطع الحماية من التسرب الأرضي (ELCB/RCD)',
            titleEn: 'Install earth-leakage breakers (ELCB/RCD) & earthing',
          ),
          ProjectChecklistItem(
            id: 'res_5',
            stage: ChecklistStage.commissioning,
            titleAr: 'تشغيل الأجهزة والمكيفات وفحص استقرار الجهد',
            titleEn: 'Run appliances/ACs & verify voltage stability',
          ),
          ProjectChecklistItem(
            id: 'res_6',
            stage: ChecklistStage.commissioning,
            titleAr: 'تسليم الضمانات ومفاتيح التشغيل للمالك',
            titleEn: 'Deliver warranties & operation keys to owner',
          ),
        ];
      case ProjectSector.infrastructure:
        return const [
          ProjectChecklistItem(
            id: 'inf_1',
            stage: ChecklistStage.preparation,
            titleAr: 'الرفع المساحي وفحص تعارضات الخدمات الأرضية',
            titleEn: 'Topographic survey & underground utility clearance',
          ),
          ProjectChecklistItem(
            id: 'inf_2',
            stage: ChecklistStage.preparation,
            titleAr: 'تأمين تصاريح السلامة المرورية والحفر والبيئة',
            titleEn: 'Secure excavation, traffic & environmental permits',
          ),
          ProjectChecklistItem(
            id: 'inf_3',
            stage: ChecklistStage.execution,
            titleAr: 'تمديد الخطوط الرئيسية/الكابلات وتركيب غرف التفتيش أو المحولات',
            titleEn: 'Lay main pipelines/cables & install manholes/transformers',
          ),
          ProjectChecklistItem(
            id: 'inf_4',
            stage: ChecklistStage.execution,
            titleAr: 'إجراء اختبارات الضغط الهيدروستاتيكي أو الجهد العالي (Hi-Pot)',
            titleEn: 'Perform hydrostatic pressure or Hi-Pot cable testing',
          ),
          ProjectChecklistItem(
            id: 'inf_5',
            stage: ChecklistStage.commissioning,
            titleAr: 'ربط أنظمة المراقبة (SCADA/Telemetry) واختبار الضخ/التغذية',
            titleEn: 'Integrate SCADA/telemetry & run full supply commissioning',
          ),
          ProjectChecklistItem(
            id: 'inf_6',
            stage: ChecklistStage.commissioning,
            titleAr: 'إعادة تأهيل الموقع وتوثيق إحداثيات التسليم النهائي',
            titleEn: 'Site reinstatement & final GIS As-Built documentation',
          ),
        ];
      case ProjectSector.custom:
        return const [
          ProjectChecklistItem(
            id: 'cus_1',
            stage: ChecklistStage.preparation,
            titleAr: 'تحديد نطاق العمل والمتطلبات الفنية الأولية',
            titleEn: 'Define scope of work & baseline technical specs',
          ),
          ProjectChecklistItem(
            id: 'cus_2',
            stage: ChecklistStage.preparation,
            titleAr: 'تجهيز المواد والمعدات وتقييم المخاطر',
            titleEn: 'Mobilize materials, tools & risk assessment',
          ),
          ProjectChecklistItem(
            id: 'cus_3',
            stage: ChecklistStage.execution,
            titleAr: 'تنفيذ الأعمال الميدانية وفق المواصفات',
            titleEn: 'Execute field works per technical specifications',
          ),
          ProjectChecklistItem(
            id: 'cus_4',
            stage: ChecklistStage.execution,
            titleAr: 'إجراء الفحوصات والاختبارات القياسية',
            titleEn: 'Conduct standard quality & safety inspections',
          ),
          ProjectChecklistItem(
            id: 'cus_5',
            stage: ChecklistStage.commissioning,
            titleAr: 'التشغيل التجريبي والتحقق من الأداء',
            titleEn: 'Trial operation & performance verification',
          ),
          ProjectChecklistItem(
            id: 'cus_6',
            stage: ChecklistStage.commissioning,
            titleAr: 'التسليم النهائي وتوثيق الملاحظات',
            titleEn: 'Final handover & closeout documentation',
          ),
        ];
    }
  }
}
