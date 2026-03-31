// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'task.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class TaskAdapter extends TypeAdapter<Task> {
  @override
  final int typeId = 3;

  @override
  Task read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return Task(
      id: fields[0] as String,
      projectId: fields[1] as String,
      name: fields[2] as String,
      wbs: fields[3] as int?,
      wbsString: fields[4] as String?,
      startDate: fields[5] as DateTime?,
      finishDate: fields[6] as DateTime?,
      baselineStartDate: fields[7] as DateTime?,
      baselineFinishDate: fields[8] as DateTime?,
      durationDays: fields[9] as int,
      work: fields[10] as int?,
      percentComplete: fields[11] as int?,
      percentWorkComplete: fields[12] as int?,
      constraintType: fields[13] as TaskConstraint,
      constraintDate: fields[14] as DateTime?,
      type: fields[15] as TaskType,
      isMilestone: fields[16] as bool,
      isSummary: fields[17] as bool,
      isCritical: fields[18] as bool,
      notes: fields[19] as String?,
      predecessorIds: fields[20] as String?,
      priority: fields[21] as int?,
      cost: fields[22] as int?,
      baselineCost: fields[23] as int?,
      actualCost: fields[24] as int?,
      actualStartDate: fields[25] as DateTime?,
      actualFinishDate: fields[26] as DateTime?,
      outlineLevel: fields[27] as int?,
      outlineNumber: fields[28] as String?,
      resourceId: fields[29] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, Task obj) {
    writer
      ..writeByte(30)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.projectId)
      ..writeByte(2)
      ..write(obj.name)
      ..writeByte(3)
      ..write(obj.wbs)
      ..writeByte(4)
      ..write(obj.wbsString)
      ..writeByte(5)
      ..write(obj.startDate)
      ..writeByte(6)
      ..write(obj.finishDate)
      ..writeByte(7)
      ..write(obj.baselineStartDate)
      ..writeByte(8)
      ..write(obj.baselineFinishDate)
      ..writeByte(9)
      ..write(obj.durationDays)
      ..writeByte(10)
      ..write(obj.work)
      ..writeByte(11)
      ..write(obj.percentComplete)
      ..writeByte(12)
      ..write(obj.percentWorkComplete)
      ..writeByte(13)
      ..write(obj.constraintType)
      ..writeByte(14)
      ..write(obj.constraintDate)
      ..writeByte(15)
      ..write(obj.type)
      ..writeByte(16)
      ..write(obj.isMilestone)
      ..writeByte(17)
      ..write(obj.isSummary)
      ..writeByte(18)
      ..write(obj.isCritical)
      ..writeByte(19)
      ..write(obj.notes)
      ..writeByte(20)
      ..write(obj.predecessorIds)
      ..writeByte(21)
      ..write(obj.priority)
      ..writeByte(22)
      ..write(obj.cost)
      ..writeByte(23)
      ..write(obj.baselineCost)
      ..writeByte(24)
      ..write(obj.actualCost)
      ..writeByte(25)
      ..write(obj.actualStartDate)
      ..writeByte(26)
      ..write(obj.actualFinishDate)
      ..writeByte(27)
      ..write(obj.outlineLevel)
      ..writeByte(28)
      ..write(obj.outlineNumber)
      ..writeByte(29)
      ..write(obj.resourceId);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TaskAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class TaskTypeAdapter extends TypeAdapter<TaskType> {
  @override
  final int typeId = 1;

  @override
  TaskType read(BinaryReader reader) {
    switch (reader.readByte()) {
      case 0:
        return TaskType.fixedUnits;
      case 1:
        return TaskType.fixedWork;
      case 2:
        return TaskType.fixedDuration;
      default:
        return TaskType.fixedUnits;
    }
  }

  @override
  void write(BinaryWriter writer, TaskType obj) {
    switch (obj) {
      case TaskType.fixedUnits:
        writer.writeByte(0);
        break;
      case TaskType.fixedWork:
        writer.writeByte(1);
        break;
      case TaskType.fixedDuration:
        writer.writeByte(2);
        break;
    }
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TaskTypeAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class TaskConstraintAdapter extends TypeAdapter<TaskConstraint> {
  @override
  final int typeId = 2;

  @override
  TaskConstraint read(BinaryReader reader) {
    switch (reader.readByte()) {
      case 0:
        return TaskConstraint.asSoonAsPossible;
      case 1:
        return TaskConstraint.asLateAsPossible;
      case 2:
        return TaskConstraint.mustStartOn;
      case 3:
        return TaskConstraint.mustFinishOn;
      case 4:
        return TaskConstraint.startNoEarlierThan;
      case 5:
        return TaskConstraint.startNoLaterThan;
      case 6:
        return TaskConstraint.finishNoEarlierThan;
      case 7:
        return TaskConstraint.finishNoLaterThan;
      default:
        return TaskConstraint.asSoonAsPossible;
    }
  }

  @override
  void write(BinaryWriter writer, TaskConstraint obj) {
    switch (obj) {
      case TaskConstraint.asSoonAsPossible:
        writer.writeByte(0);
        break;
      case TaskConstraint.asLateAsPossible:
        writer.writeByte(1);
        break;
      case TaskConstraint.mustStartOn:
        writer.writeByte(2);
        break;
      case TaskConstraint.mustFinishOn:
        writer.writeByte(3);
        break;
      case TaskConstraint.startNoEarlierThan:
        writer.writeByte(4);
        break;
      case TaskConstraint.startNoLaterThan:
        writer.writeByte(5);
        break;
      case TaskConstraint.finishNoEarlierThan:
        writer.writeByte(6);
        break;
      case TaskConstraint.finishNoLaterThan:
        writer.writeByte(7);
        break;
    }
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TaskConstraintAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
