// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'project.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class ProjectAdapter extends TypeAdapter<Project> {
  @override
  final int typeId = 0;

  @override
  Project read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return Project(
      id: fields[0] as String,
      name: fields[1] as String,
      description: fields[2] as String?,
      startDate: fields[3] as DateTime,
      finishDate: fields[4] as DateTime?,
      baselineStartDate: fields[5] as DateTime?,
      baselineFinishDate: fields[6] as DateTime?,
      statusDate: fields[7] as int,
      currentDate: fields[8] as int?,
      author: fields[9] as String?,
      company: fields[10] as String?,
      filePath: fields[11] as String?,
      lastModified: fields[12] as DateTime?,
      taskIds: (fields[13] as List?)?.cast<String>(),
      resourceIds: (fields[14] as List?)?.cast<String>(),
    );
  }

  @override
  void write(BinaryWriter writer, Project obj) {
    writer
      ..writeByte(15)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.name)
      ..writeByte(2)
      ..write(obj.description)
      ..writeByte(3)
      ..write(obj.startDate)
      ..writeByte(4)
      ..write(obj.finishDate)
      ..writeByte(5)
      ..write(obj.baselineStartDate)
      ..writeByte(6)
      ..write(obj.baselineFinishDate)
      ..writeByte(7)
      ..write(obj.statusDate)
      ..writeByte(8)
      ..write(obj.currentDate)
      ..writeByte(9)
      ..write(obj.author)
      ..writeByte(10)
      ..write(obj.company)
      ..writeByte(11)
      ..write(obj.filePath)
      ..writeByte(12)
      ..write(obj.lastModified)
      ..writeByte(13)
      ..write(obj.taskIds)
      ..writeByte(14)
      ..write(obj.resourceIds);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ProjectAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
