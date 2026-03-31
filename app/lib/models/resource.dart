import 'package:hive/hive.dart';

part 'resource.g.dart';

@HiveType(typeId: 4)
class Resource extends HiveObject {
  @HiveField(0)
  String id;

  @HiveField(1)
  String projectId;

  @HiveField(2)
  String name;

  @HiveField(3)
  ResourceType type;

  @HiveField(4)
  String? initials;

  @HiveField(5)
  String? group;

  @HiveField(6)
  String? email;

  @HiveField(7)
  String? phone;

  @HiveField(8)
  int? maxUnits; // Maximum units as percentage (100 = 100%)

  @HiveField(9)
  double? peakUnits;

  @HiveField(10)
  bool isEnterprise;

  @HiveField(11)
  bool isGeneric;

  @HiveField(12)
  int? standardRate; // Rate per hour in cents

  @HiveField(13)
  int? overtimeRate; // Overtime rate per hour in cents

  @HiveField(14)
  int? costPerUse;

  @HiveField(15)
  double? accrualAtStart;

  @HiveField(16)
  int? work; // Total work assigned in minutes

  @HiveField(17)
  int? actualWork; // Actual work completed in minutes

  @HiveField(18)
  int? remainingWork; // Remaining work in minutes

  @HiveField(19)
  double? percentWorkComplete;

  @HiveField(20)
  DateTime? availableFrom;

  @HiveField(21)
  DateTime? availableTo;

  @HiveField(22)
  String? notes;

  @HiveField(23)
  String? code;

  @HiveField(24)
  List<String> taskIds; // IDs of tasks assigned to this resource

  Resource({
    required this.id,
    required this.projectId,
    required this.name,
    this.type = ResourceType.member,
    this.initials,
    this.group,
    this.email,
    this.phone,
    this.maxUnits,
    this.peakUnits,
    this.isEnterprise = false,
    this.isGeneric = false,
    this.standardRate,
    this.overtimeRate,
    this.costPerUse,
    this.accrualAtStart,
    this.work,
    this.actualWork,
    this.remainingWork,
    this.percentWorkComplete,
    this.availableFrom,
    this.availableTo,
    this.notes,
    this.code,
    List<String>? taskIds,
  }) : taskIds = taskIds ?? [];

  factory Resource.create({required String projectId}) {
    return Resource(
      id: _generateId(),
      projectId: projectId,
      name: 'New Resource',
      type: ResourceType.member,
      maxUnits: 100,
    );
  }

  static String _generateId() {
    return 'res_${DateTime.now().millisecondsSinceEpoch}_${_randomString(8)}';
  }

  static String _randomString(int length) {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final random = DateTime.now().microsecondsSinceEpoch;
    final codeUnits = List.generate(
      length,
      (index) => chars.codeUnitAt((random + index) % chars.length),
    );
    return String.fromCharCodes(codeUnits);
  }

  double get maxUnitsAsDecimal => (maxUnits ?? 100) / 100.0;
  double get standardRatePerHour => (standardRate ?? 0) / 100.0;
  double get overtimeRatePerHour => (overtimeRate ?? 0) / 100.0;
  double get costPerUseValue => (costPerUse ?? 0) / 100.0;

  double get totalWorkHours => (work ?? 0) / 60.0;
  double get actualWorkHours => (actualWork ?? 0) / 60.0;
  double get remainingWorkHours => (remainingWork ?? 0) / 60.0;

  bool get isMember => type == ResourceType.member;
  bool get isBackup => type == ResourceType.backup;

  Resource copyWith({
    String? id,
    String? projectId,
    String? name,
    ResourceType? type,
    String? initials,
    String? group,
    String? email,
    String? phone,
    int? maxUnits,
    double? peakUnits,
    bool? isEnterprise,
    bool? isGeneric,
    int? standardRate,
    int? overtimeRate,
    int? costPerUse,
    double? accrualAtStart,
    int? work,
    int? actualWork,
    int? remainingWork,
    double? percentWorkComplete,
    DateTime? availableFrom,
    DateTime? availableTo,
    String? notes,
    String? code,
    List<String>? taskIds,
  }) {
    return Resource(
      id: id ?? this.id,
      projectId: projectId ?? this.projectId,
      name: name ?? this.name,
      type: type ?? this.type,
      initials: initials ?? this.initials,
      group: group ?? this.group,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      maxUnits: maxUnits ?? this.maxUnits,
      peakUnits: peakUnits ?? this.peakUnits,
      isEnterprise: isEnterprise ?? this.isEnterprise,
      isGeneric: isGeneric ?? this.isGeneric,
      standardRate: standardRate ?? this.standardRate,
      overtimeRate: overtimeRate ?? this.overtimeRate,
      costPerUse: costPerUse ?? this.costPerUse,
      accrualAtStart: accrualAtStart ?? this.accrualAtStart,
      work: work ?? this.work,
      actualWork: actualWork ?? this.actualWork,
      remainingWork: remainingWork ?? this.remainingWork,
      percentWorkComplete: percentWorkComplete ?? this.percentWorkComplete,
      availableFrom: availableFrom ?? this.availableFrom,
      availableTo: availableTo ?? this.availableTo,
      notes: notes ?? this.notes,
      code: code ?? this.code,
      taskIds: taskIds ?? this.taskIds,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'projectId': projectId,
      'name': name,
      'type': type.index,
      'initials': initials,
      'group': group,
      'email': email,
      'phone': phone,
      'maxUnits': maxUnits,
      'peakUnits': peakUnits,
      'isEnterprise': isEnterprise,
      'isGeneric': isGeneric,
      'standardRate': standardRate,
      'overtimeRate': overtimeRate,
      'costPerUse': costPerUse,
      'accrualAtStart': accrualAtStart,
      'work': work,
      'actualWork': actualWork,
      'remainingWork': remainingWork,
      'percentWorkComplete': percentWorkComplete,
      'availableFrom': availableFrom?.toIso8601String(),
      'availableTo': availableTo?.toIso8601String(),
      'notes': notes,
      'code': code,
      'taskIds': taskIds,
    };
  }

  factory Resource.fromJson(Map<String, dynamic> json) {
    return Resource(
      id: json['id'] as String,
      projectId: json['projectId'] as String,
      name: json['name'] as String,
      type: ResourceType.values[json['type'] as int],
      initials: json['initials'] as String?,
      group: json['group'] as String?,
      email: json['email'] as String?,
      phone: json['phone'] as String?,
      maxUnits: json['maxUnits'] as int?,
      peakUnits: json['peakUnits'] as double?,
      isEnterprise: json['isEnterprise'] as bool? ?? false,
      isGeneric: json['isGeneric'] as bool? ?? false,
      standardRate: json['standardRate'] as int?,
      overtimeRate: json['overtimeRate'] as int?,
      costPerUse: json['costPerUse'] as int?,
      accrualAtStart: json['accrualAtStart'] as double?,
      work: json['work'] as int?,
      actualWork: json['actualWork'] as int?,
      remainingWork: json['remainingWork'] as int?,
      percentWorkComplete: json['percentWorkComplete'] as double?,
      availableFrom: json['availableFrom'] != null
          ? DateTime.parse(json['availableFrom'] as String)
          : null,
      availableTo: json['availableTo'] != null
          ? DateTime.parse(json['availableTo'] as String)
          : null,
      notes: json['notes'] as String?,
      code: json['code'] as String?,
      taskIds: (json['taskIds'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          [],
    );
  }
}

@HiveType(typeId: 5)
enum ResourceType {
  @HiveField(0)
  member,
  @HiveField(1)
  backup,
}
