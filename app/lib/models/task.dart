import 'package:hive/hive.dart';

part 'task.g.dart';

@HiveType(typeId: 1)
enum TaskType {
  @HiveField(0)
  fixedUnits,
  @HiveField(1)
  fixedWork,
  @HiveField(2)
  fixedDuration,
}

@HiveType(typeId: 2)
enum TaskConstraint {
  @HiveField(0)
  asSoonAsPossible,
  @HiveField(1)
  asLateAsPossible,
  @HiveField(2)
  mustStartOn,
  @HiveField(3)
  mustFinishOn,
  @HiveField(4)
  startNoEarlierThan,
  @HiveField(5)
  startNoLaterThan,
  @HiveField(6)
  finishNoEarlierThan,
  @HiveField(7)
  finishNoLaterThan,
}

@HiveType(typeId: 3)
class Task extends HiveObject {
  @HiveField(0)
  String id;

  @HiveField(1)
  String projectId;

  @HiveField(2)
  String name;

  @HiveField(3)
  int? wbs; // Work Breakdown Structure level

  @HiveField(4)
  String? wbsString; // WBS as string (e.g., "1.2.3")

  @HiveField(5)
  DateTime? startDate;

  @HiveField(6)
  DateTime? finishDate;

  @HiveField(7)
  DateTime? baselineStartDate;

  @HiveField(8)
  DateTime? baselineFinishDate;

  @HiveField(9)
  int durationDays; // Duration in calendar days

  @HiveField(10)
  int? work; // Work in minutes

  @HiveField(11)
  int? percentComplete;

  @HiveField(12)
  int? percentWorkComplete;

  @HiveField(13)
  TaskConstraint constraintType;

  @HiveField(14)
  DateTime? constraintDate;

  @HiveField(15)
  TaskType type;

  @HiveField(16)
  bool isMilestone;

  @HiveField(17)
  bool isSummary;

  @HiveField(18)
  bool isCritical;

  @HiveField(19)
  String? notes;

  @HiveField(20)
  String? predecessorIds; // Comma-separated predecessor task IDs

  @HiveField(21)
  int? priority;

  @HiveField(22)
  int? cost;

  @HiveField(23)
  int? baselineCost;

  @HiveField(24)
  int? actualCost;

  @HiveField(25)
  DateTime? actualStartDate;

  @HiveField(26)
  DateTime? actualFinishDate;

  @HiveField(27)
  int? outlineLevel;

  @HiveField(28)
  String? outlineNumber;

  @HiveField(29)
  String? resourceId;

  Task({
    required this.id,
    required this.projectId,
    required this.name,
    this.wbs,
    this.wbsString,
    this.startDate,
    this.finishDate,
    this.baselineStartDate,
    this.baselineFinishDate,
    required this.durationDays,
    this.work,
    this.percentComplete,
    this.percentWorkComplete,
    this.constraintType = TaskConstraint.asSoonAsPossible,
    this.constraintDate,
    this.type = TaskType.fixedUnits,
    this.isMilestone = false,
    this.isSummary = false,
    this.isCritical = false,
    this.notes,
    this.predecessorIds,
    this.priority,
    this.cost,
    this.baselineCost,
    this.actualCost,
    this.actualStartDate,
    this.actualFinishDate,
    this.outlineLevel,
    this.outlineNumber,
    this.resourceId,
  });

  factory Task.create({required String projectId}) {
    return Task(
      id: _generateId(),
      projectId: projectId,
      name: 'New Task',
      durationDays: 1,
      constraintType: TaskConstraint.asSoonAsPossible,
      type: TaskType.fixedUnits,
    );
  }

  static String _generateId() {
    return 'task_${DateTime.now().millisecondsSinceEpoch}_${_randomString(8)}';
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

  List<String> get predecessors {
    if (predecessorIds == null || predecessorIds!.isEmpty) {
      return [];
    }
    return predecessorIds!.split(',').where((s) => s.isNotEmpty).toList();
  }

  double get durationInDays => durationDays.toDouble();
  double get workInHours => (work ?? 0) / 60.0;

  Task copyWith({
    String? id,
    String? projectId,
    String? name,
    int? wbs,
    String? wbsString,
    DateTime? startDate,
    DateTime? finishDate,
    DateTime? baselineStartDate,
    DateTime? baselineFinishDate,
    int? durationDays,
    int? work,
    int? percentComplete,
    int? percentWorkComplete,
    TaskConstraint? constraintType,
    DateTime? constraintDate,
    TaskType? type,
    bool? isMilestone,
    bool? isSummary,
    bool? isCritical,
    String? notes,
    String? predecessorIds,
    int? priority,
    int? cost,
    int? baselineCost,
    int? actualCost,
    DateTime? actualStartDate,
    DateTime? actualFinishDate,
    int? outlineLevel,
    String? outlineNumber,
    String? resourceId,
  }) {
    return Task(
      id: id ?? this.id,
      projectId: projectId ?? this.projectId,
      name: name ?? this.name,
      wbs: wbs ?? this.wbs,
      wbsString: wbsString ?? this.wbsString,
      startDate: startDate ?? this.startDate,
      finishDate: finishDate ?? this.finishDate,
      baselineStartDate: baselineStartDate ?? this.baselineStartDate,
      baselineFinishDate: baselineFinishDate ?? this.baselineFinishDate,
      durationDays: durationDays ?? this.durationDays,
      work: work ?? this.work,
      percentComplete: percentComplete ?? this.percentComplete,
      percentWorkComplete: percentWorkComplete ?? this.percentWorkComplete,
      constraintType: constraintType ?? this.constraintType,
      constraintDate: constraintDate ?? this.constraintDate,
      type: type ?? this.type,
      isMilestone: isMilestone ?? this.isMilestone,
      isSummary: isSummary ?? this.isSummary,
      isCritical: isCritical ?? this.isCritical,
      notes: notes ?? this.notes,
      predecessorIds: predecessorIds ?? this.predecessorIds,
      priority: priority ?? this.priority,
      cost: cost ?? this.cost,
      baselineCost: baselineCost ?? this.baselineCost,
      actualCost: actualCost ?? this.actualCost,
      actualStartDate: actualStartDate ?? this.actualStartDate,
      actualFinishDate: actualFinishDate ?? this.actualFinishDate,
      outlineLevel: outlineLevel ?? this.outlineLevel,
      outlineNumber: outlineNumber ?? this.outlineNumber,
      resourceId: resourceId ?? this.resourceId,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'projectId': projectId,
      'name': name,
      'wbs': wbs,
      'wbsString': wbsString,
      'startDate': startDate?.toIso8601String(),
      'finishDate': finishDate?.toIso8601String(),
      'baselineStartDate': baselineStartDate?.toIso8601String(),
      'baselineFinishDate': baselineFinishDate?.toIso8601String(),
      'durationDays': durationDays,
      'work': work,
      'percentComplete': percentComplete,
      'percentWorkComplete': percentWorkComplete,
      'constraintType': constraintType.index,
      'constraintDate': constraintDate?.toIso8601String(),
      'type': type.index,
      'isMilestone': isMilestone,
      'isSummary': isSummary,
      'isCritical': isCritical,
      'notes': notes,
      'predecessorIds': predecessorIds,
      'priority': priority,
      'cost': cost,
      'baselineCost': baselineCost,
      'actualCost': actualCost,
      'actualStartDate': actualStartDate?.toIso8601String(),
      'actualFinishDate': actualFinishDate?.toIso8601String(),
      'outlineLevel': outlineLevel,
      'outlineNumber': outlineNumber,
      'resourceId': resourceId,
    };
  }

  factory Task.fromJson(Map<String, dynamic> json) {
    return Task(
      id: json['id'] as String,
      projectId: json['projectId'] as String,
      name: json['name'] as String,
      wbs: json['wbs'] as int?,
      wbsString: json['wbsString'] as String?,
      startDate: json['startDate'] != null
          ? DateTime.parse(json['startDate'] as String)
          : null,
      finishDate: json['finishDate'] != null
          ? DateTime.parse(json['finishDate'] as String)
          : null,
      baselineStartDate: json['baselineStartDate'] != null
          ? DateTime.parse(json['baselineStartDate'] as String)
          : null,
      baselineFinishDate: json['baselineFinishDate'] != null
          ? DateTime.parse(json['baselineFinishDate'] as String)
          : null,
      durationDays: json['durationDays'] as int? ?? json['duration'] as int? ?? 1,
      work: json['work'] as int?,
      percentComplete: json['percentComplete'] as int?,
      percentWorkComplete: json['percentWorkComplete'] as int?,
      constraintType: TaskConstraint.values[json['constraintType'] as int],
      constraintDate: json['constraintDate'] != null
          ? DateTime.parse(json['constraintDate'] as String)
          : null,
      type: TaskType.values[json['type'] as int],
      isMilestone: json['isMilestone'] as bool? ?? false,
      isSummary: json['isSummary'] as bool? ?? false,
      isCritical: json['isCritical'] as bool? ?? false,
      notes: json['notes'] as String?,
      predecessorIds: json['predecessorIds'] as String?,
      priority: json['priority'] as int?,
      cost: json['cost'] as int?,
      baselineCost: json['baselineCost'] as int?,
      actualCost: json['actualCost'] as int?,
      actualStartDate: json['actualStartDate'] != null
          ? DateTime.parse(json['actualStartDate'] as String)
          : null,
      actualFinishDate: json['actualFinishDate'] != null
          ? DateTime.parse(json['actualFinishDate'] as String)
          : null,
      outlineLevel: json['outlineLevel'] as int?,
      outlineNumber: json['outlineNumber'] as String?,
      resourceId: json['resourceId'] as String?,
    );
  }
}
