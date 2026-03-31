// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'assignment.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class AssignmentAdapter extends TypeAdapter<Assignment> {
  @override
  final int typeId = 6;

  @override
  Assignment read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return Assignment(
      id: fields[0] as String,
      taskId: fields[1] as String,
      resourceId: fields[2] as String,
      units: fields[3] as int?,
      work: fields[4] as int?,
      regularWork: fields[5] as int?,
      overtimeWork: fields[6] as int?,
      start: fields[7] as DateTime?,
      finish: fields[8] as DateTime?,
      actualStart: fields[9] as DateTime?,
      actualFinish: fields[10] as DateTime?,
      cost: fields[11] as int?,
      actualCost: fields[12] as int?,
      remainingCost: fields[13] as int?,
      remainingWork: fields[14] as int?,
      percentWorkComplete: fields[15] as int?,
      peakUnits: fields[16] as double?,
      baselineWork: fields[17] as int?,
      baselineCost: fields[18] as int?,
      baselineStart: fields[19] as int?,
      baselineFinish: fields[20] as int?,
    );
  }

  @override
  void write(BinaryWriter writer, Assignment obj) {
    writer
      ..writeByte(21)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.taskId)
      ..writeByte(2)
      ..write(obj.resourceId)
      ..writeByte(3)
      ..write(obj.units)
      ..writeByte(4)
      ..write(obj.work)
      ..writeByte(5)
      ..write(obj.regularWork)
      ..writeByte(6)
      ..write(obj.overtimeWork)
      ..writeByte(7)
      ..write(obj.start)
      ..writeByte(8)
      ..write(obj.finish)
      ..writeByte(9)
      ..write(obj.actualStart)
      ..writeByte(10)
      ..write(obj.actualFinish)
      ..writeByte(11)
      ..write(obj.cost)
      ..writeByte(12)
      ..write(obj.actualCost)
      ..writeByte(13)
      ..write(obj.remainingCost)
      ..writeByte(14)
      ..write(obj.remainingWork)
      ..writeByte(15)
      ..write(obj.percentWorkComplete)
      ..writeByte(16)
      ..write(obj.peakUnits)
      ..writeByte(17)
      ..write(obj.baselineWork)
      ..writeByte(18)
      ..write(obj.baselineCost)
      ..writeByte(19)
      ..write(obj.baselineStart)
      ..writeByte(20)
      ..write(obj.baselineFinish);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AssignmentAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
