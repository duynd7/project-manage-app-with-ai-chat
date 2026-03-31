import 'package:hive/hive.dart';

part 'assignment.g.dart';

@HiveType(typeId: 6)
class Assignment extends HiveObject {
  @HiveField(0)
  String id;

  @HiveField(1)
  String taskId;

  @HiveField(2)
  String resourceId;

  @HiveField(3)
  int? units; // Units as percentage (100 = 100%)

  @HiveField(4)
  int? work; // Work in minutes

  @HiveField(5)
  int? regularWork; // Regular work in minutes

  @HiveField(6)
  int? overtimeWork; // Overtime work in minutes

  @HiveField(7)
  DateTime? start;

  @HiveField(8)
  DateTime? finish;

  @HiveField(9)
  DateTime? actualStart;

  @HiveField(10)
  DateTime? actualFinish;

  @HiveField(11)
  int? cost;

  @HiveField(12)
  int? actualCost;

  @HiveField(13)
  int? remainingCost;

  @HiveField(14)
  int? remainingWork;

  @HiveField(15)
  int? percentWorkComplete;

  @HiveField(16)
  double? peakUnits;

  @HiveField(17)
  int? baselineWork;

  @HiveField(18)
  int? baselineCost;

  @HiveField(19)
  int? baselineStart; // Unix timestamp

  @HiveField(20)
  int? baselineFinish; // Unix timestamp

  Assignment({
    required this.id,
    required this.taskId,
    required this.resourceId,
    this.units,
    this.work,
    this.regularWork,
    this.overtimeWork,
    this.start,
    this.finish,
    this.actualStart,
    this.actualFinish,
    this.cost,
    this.actualCost,
    this.remainingCost,
    this.remainingWork,
    this.percentWorkComplete,
    this.peakUnits,
    this.baselineWork,
    this.baselineCost,
    this.baselineStart,
    this.baselineFinish,
  });

  factory Assignment.create({required String taskId, required String resourceId}) {
    return Assignment(
      id: _generateId(),
      taskId: taskId,
      resourceId: resourceId,
      units: 100,
    );
  }

  static String _generateId() {
    return 'assign_${DateTime.now().millisecondsSinceEpoch}_${_randomString(8)}';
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

  double get unitsAsDecimal => (units ?? 100) / 100.0;
  double get workHours => (work ?? 0) / 60.0;
  double get regularWorkHours => (regularWork ?? 0) / 60.0;
  double get overtimeWorkHours => (overtimeWork ?? 0) / 60.0;
  double get baselineWorkHours => (baselineWork ?? 0) / 60.0;

  Assignment copyWith({
    String? id,
    String? taskId,
    String? resourceId,
    int? units,
    int? work,
    int? regularWork,
    int? overtimeWork,
    DateTime? start,
    DateTime? finish,
    DateTime? actualStart,
    DateTime? actualFinish,
    int? cost,
    int? actualCost,
    int? remainingCost,
    int? remainingWork,
    int? percentWorkComplete,
    double? peakUnits,
    int? baselineWork,
    int? baselineCost,
    int? baselineStart,
    int? baselineFinish,
  }) {
    return Assignment(
      id: id ?? this.id,
      taskId: taskId ?? this.taskId,
      resourceId: resourceId ?? this.resourceId,
      units: units ?? this.units,
      work: work ?? this.work,
      regularWork: regularWork ?? this.regularWork,
      overtimeWork: overtimeWork ?? this.overtimeWork,
      start: start ?? this.start,
      finish: finish ?? this.finish,
      actualStart: actualStart ?? this.actualStart,
      actualFinish: actualFinish ?? this.actualFinish,
      cost: cost ?? this.cost,
      actualCost: actualCost ?? this.actualCost,
      remainingCost: remainingCost ?? this.remainingCost,
      remainingWork: remainingWork ?? this.remainingWork,
      percentWorkComplete: percentWorkComplete ?? this.percentWorkComplete,
      peakUnits: peakUnits ?? this.peakUnits,
      baselineWork: baselineWork ?? this.baselineWork,
      baselineCost: baselineCost ?? this.baselineCost,
      baselineStart: baselineStart ?? this.baselineStart,
      baselineFinish: baselineFinish ?? this.baselineFinish,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'taskId': taskId,
      'resourceId': resourceId,
      'units': units,
      'work': work,
      'regularWork': regularWork,
      'overtimeWork': overtimeWork,
      'start': start?.toIso8601String(),
      'finish': finish?.toIso8601String(),
      'actualStart': actualStart?.toIso8601String(),
      'actualFinish': actualFinish?.toIso8601String(),
      'cost': cost,
      'actualCost': actualCost,
      'remainingCost': remainingCost,
      'remainingWork': remainingWork,
      'percentWorkComplete': percentWorkComplete,
      'peakUnits': peakUnits,
      'baselineWork': baselineWork,
      'baselineCost': baselineCost,
      'baselineStart': baselineStart,
      'baselineFinish': baselineFinish,
    };
  }

  factory Assignment.fromJson(Map<String, dynamic> json) {
    return Assignment(
      id: json['id'] as String,
      taskId: json['taskId'] as String,
      resourceId: json['resourceId'] as String,
      units: json['units'] as int?,
      work: json['work'] as int?,
      regularWork: json['regularWork'] as int?,
      overtimeWork: json['overtimeWork'] as int?,
      start: json['start'] != null ? DateTime.parse(json['start'] as String) : null,
      finish: json['finish'] != null ? DateTime.parse(json['finish'] as String) : null,
      actualStart: json['actualStart'] != null ? DateTime.parse(json['actualStart'] as String) : null,
      actualFinish: json['actualFinish'] != null ? DateTime.parse(json['actualFinish'] as String) : null,
      cost: json['cost'] as int?,
      actualCost: json['actualCost'] as int?,
      remainingCost: json['remainingCost'] as int?,
      remainingWork: json['remainingWork'] as int?,
      percentWorkComplete: json['percentWorkComplete'] as int?,
      peakUnits: json['peakUnits'] as double?,
      baselineWork: json['baselineWork'] as int?,
      baselineCost: json['baselineCost'] as int?,
      baselineStart: json['baselineStart'] as int?,
      baselineFinish: json['baselineFinish'] as int?,
    );
  }
}
