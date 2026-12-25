import 'dart:convert';

class MotorRewindingCardModel {
  final String id;
  final String title;
  final String power;
  final String voltage;
  final String frequency;
  final String rpm;
  final String connectionType;
  final String groupConnection;
  final String slotsCount;
  final String coilPitch;
  final String turnsCount;
  final String wireGauge;
  final String copperWeight;
  final String notes;
  final String createdAt;
  final String updatedAt;

  const MotorRewindingCardModel({
    required this.id,
    this.title = '',
    this.power = '',
    this.voltage = '380V',
    this.frequency = '50Hz',
    this.rpm = '1450',
    this.connectionType = 'Delta (Δ)',
    this.groupConnection = 'Series',
    this.slotsCount = '24',
    this.coilPitch = '1-7',
    this.turnsCount = '',
    this.wireGauge = '',
    this.copperWeight = '',
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
  });

  factory MotorRewindingCardModel.createNew({String title = ''}) {
    final now = DateTime.now().toIso8601String();
    return MotorRewindingCardModel(
      id: 'REW_${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      createdAt: now,
      updatedAt: now,
    );
  }

  String displayTitle(bool isRtl) {
    if (title.trim().isNotEmpty) return title.trim();
    final p = power.trim().isNotEmpty ? power.trim() : (isRtl ? 'محرك كهربائي' : 'Electric Motor');
    final v = voltage.trim().isNotEmpty ? ' • ${voltage.trim()}' : '';
    return '$p$v';
  }

  MotorRewindingCardModel copyWith({
    String? id,
    String? title,
    String? power,
    String? voltage,
    String? frequency,
    String? rpm,
    String? connectionType,
    String? groupConnection,
    String? slotsCount,
    String? coilPitch,
    String? turnsCount,
    String? wireGauge,
    String? copperWeight,
    String? notes,
    String? createdAt,
    String? updatedAt,
  }) {
    return MotorRewindingCardModel(
      id: id ?? this.id,
      title: title ?? this.title,
      power: power ?? this.power,
      voltage: voltage ?? this.voltage,
      frequency: frequency ?? this.frequency,
      rpm: rpm ?? this.rpm,
      connectionType: connectionType ?? this.connectionType,
      groupConnection: groupConnection ?? this.groupConnection,
      slotsCount: slotsCount ?? this.slotsCount,
      coilPitch: coilPitch ?? this.coilPitch,
      turnsCount: turnsCount ?? this.turnsCount,
      wireGauge: wireGauge ?? this.wireGauge,
      copperWeight: copperWeight ?? this.copperWeight,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? DateTime.now().toIso8601String(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'power': power,
        'voltage': voltage,
        'frequency': frequency,
        'rpm': rpm,
        'connectionType': connectionType,
        'groupConnection': groupConnection,
        'slotsCount': slotsCount,
        'coilPitch': coilPitch,
        'turnsCount': turnsCount,
        'wireGauge': wireGauge,
        'copperWeight': copperWeight,
        'notes': notes,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
      };

  factory MotorRewindingCardModel.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now().toIso8601String();
    return MotorRewindingCardModel(
      id: json['id']?.toString() ?? 'REW_${DateTime.now().millisecondsSinceEpoch}',
      title: json['title']?.toString() ?? '',
      power: json['power']?.toString() ?? '',
      voltage: json['voltage']?.toString() ?? '380V',
      frequency: json['frequency']?.toString() ?? '50Hz',
      rpm: json['rpm']?.toString() ?? '1450',
      connectionType: json['connectionType']?.toString() ?? 'Delta (Δ)',
      groupConnection: json['groupConnection']?.toString() ?? 'Series',
      slotsCount: json['slotsCount']?.toString() ?? '24',
      coilPitch: json['coilPitch']?.toString() ?? '1-7',
      turnsCount: json['turnsCount']?.toString() ?? '',
      wireGauge: json['wireGauge']?.toString() ?? '',
      copperWeight: json['copperWeight']?.toString() ?? '',
      notes: json['notes']?.toString() ?? '',
      createdAt: json['createdAt']?.toString() ?? now,
      updatedAt: json['updatedAt']?.toString() ?? now,
    );
  }

  static String encodeList(List<MotorRewindingCardModel> cards) =>
      jsonEncode(cards.map((c) => c.toJson()).toList());

  static List<MotorRewindingCardModel> decodeList(String raw) {
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map((e) => MotorRewindingCardModel.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }
}
