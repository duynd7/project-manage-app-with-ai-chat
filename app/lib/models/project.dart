import 'package:hive/hive.dart';

part 'project.g.dart';

@HiveType(typeId: 0)
class Project extends HiveObject {
  @HiveField(0)
  String id;

  @HiveField(1)
  String name;

  @HiveField(2)
  String? description;

  @HiveField(3)
  DateTime startDate;

  @HiveField(4)
  DateTime? finishDate;

  @HiveField(5)
  DateTime? baselineStartDate;

  @HiveField(6)
  DateTime? baselineFinishDate;

  @HiveField(7)
  int statusDate; // Unix timestamp

  @HiveField(8)
  int? currentDate; // Unix timestamp

  @HiveField(9)
  String? author;

  @HiveField(10)
  String? company;

  @HiveField(11)
  String? filePath;

  @HiveField(12)
  DateTime? lastModified;

  @HiveField(13)
  List<String> taskIds;

  @HiveField(14)
  List<String> resourceIds;

  Project({
    required this.id,
    required this.name,
    this.description,
    required this.startDate,
    this.finishDate,
    this.baselineStartDate,
    this.baselineFinishDate,
    required this.statusDate,
    this.currentDate,
    this.author,
    this.company,
    this.filePath,
    this.lastModified,
    List<String>? taskIds,
    List<String>? resourceIds,
  })  : taskIds = taskIds ?? [],
        resourceIds = resourceIds ?? [];

  factory Project.create() {
    return Project(
      id: _generateId(),
      name: 'New Project',
      startDate: DateTime.now(),
      statusDate: DateTime.now().millisecondsSinceEpoch,
    );
  }

  static String _generateId() {
    return 'proj_${DateTime.now().millisecondsSinceEpoch}_${_randomString(8)}';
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

  Project copyWith({
    String? id,
    String? name,
    String? description,
    DateTime? startDate,
    DateTime? finishDate,
    DateTime? baselineStartDate,
    DateTime? baselineFinishDate,
    int? statusDate,
    int? currentDate,
    String? author,
    String? company,
    String? filePath,
    DateTime? lastModified,
    List<String>? taskIds,
    List<String>? resourceIds,
  }) {
    return Project(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      startDate: startDate ?? this.startDate,
      finishDate: finishDate ?? this.finishDate,
      baselineStartDate: baselineStartDate ?? this.baselineStartDate,
      baselineFinishDate: baselineFinishDate ?? this.baselineFinishDate,
      statusDate: statusDate ?? this.statusDate,
      currentDate: currentDate ?? this.currentDate,
      author: author ?? this.author,
      company: company ?? this.company,
      filePath: filePath ?? this.filePath,
      lastModified: lastModified ?? this.lastModified,
      taskIds: taskIds ?? this.taskIds,
      resourceIds: resourceIds ?? this.resourceIds,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'startDate': startDate.toIso8601String(),
      'finishDate': finishDate?.toIso8601String(),
      'baselineStartDate': baselineStartDate?.toIso8601String(),
      'baselineFinishDate': baselineFinishDate?.toIso8601String(),
      'statusDate': statusDate,
      'currentDate': currentDate,
      'author': author,
      'company': company,
      'filePath': filePath,
      'lastModified': lastModified?.toIso8601String(),
      'taskIds': taskIds,
      'resourceIds': resourceIds,
    };
  }

  factory Project.fromJson(Map<String, dynamic> json) {
    return Project(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      startDate: DateTime.parse(json['startDate'] as String),
      finishDate: json['finishDate'] != null
          ? DateTime.parse(json['finishDate'] as String)
          : null,
      baselineStartDate: json['baselineStartDate'] != null
          ? DateTime.parse(json['baselineStartDate'] as String)
          : null,
      baselineFinishDate: json['baselineFinishDate'] != null
          ? DateTime.parse(json['baselineFinishDate'] as String)
          : null,
      statusDate: json['statusDate'] as int,
      currentDate: json['currentDate'] as int?,
      author: json['author'] as String?,
      company: json['company'] as String?,
      filePath: json['filePath'] as String?,
      lastModified: json['lastModified'] != null
          ? DateTime.parse(json['lastModified'] as String)
          : null,
      taskIds: (json['taskIds'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          [],
      resourceIds: (json['resourceIds'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          [],
    );
  }
}
