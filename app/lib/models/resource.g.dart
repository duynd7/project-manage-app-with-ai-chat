// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'resource.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class ResourceAdapter extends TypeAdapter<Resource> {
  @override
  final int typeId = 4;

  @override
  Resource read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return Resource(
      id: fields[0] as String,
      projectId: fields[1] as String,
      name: fields[2] as String,
      type: fields[3] as ResourceType,
      initials: fields[4] as String?,
      group: fields[5] as String?,
      email: fields[6] as String?,
      phone: fields[7] as String?,
      maxUnits: fields[8] as int?,
      peakUnits: fields[9] as double?,
      isEnterprise: fields[10] as bool,
      isGeneric: fields[11] as bool,
      standardRate: fields[12] as int?,
      overtimeRate: fields[13] as int?,
      costPerUse: fields[14] as int?,
      accrualAtStart: fields[15] as double?,
      work: fields[16] as int?,
      actualWork: fields[17] as int?,
      remainingWork: fields[18] as int?,
      percentWorkComplete: fields[19] as double?,
      availableFrom: fields[20] as DateTime?,
      availableTo: fields[21] as DateTime?,
      notes: fields[22] as String?,
      code: fields[23] as String?,
      taskIds: (fields[24] as List?)?.cast<String>(),
    );
  }

  @override
  void write(BinaryWriter writer, Resource obj) {
    writer
      ..writeByte(25)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.projectId)
      ..writeByte(2)
      ..write(obj.name)
      ..writeByte(3)
      ..write(obj.type)
      ..writeByte(4)
      ..write(obj.initials)
      ..writeByte(5)
      ..write(obj.group)
      ..writeByte(6)
      ..write(obj.email)
      ..writeByte(7)
      ..write(obj.phone)
      ..writeByte(8)
      ..write(obj.maxUnits)
      ..writeByte(9)
      ..write(obj.peakUnits)
      ..writeByte(10)
      ..write(obj.isEnterprise)
      ..writeByte(11)
      ..write(obj.isGeneric)
      ..writeByte(12)
      ..write(obj.standardRate)
      ..writeByte(13)
      ..write(obj.overtimeRate)
      ..writeByte(14)
      ..write(obj.costPerUse)
      ..writeByte(15)
      ..write(obj.accrualAtStart)
      ..writeByte(16)
      ..write(obj.work)
      ..writeByte(17)
      ..write(obj.actualWork)
      ..writeByte(18)
      ..write(obj.remainingWork)
      ..writeByte(19)
      ..write(obj.percentWorkComplete)
      ..writeByte(20)
      ..write(obj.availableFrom)
      ..writeByte(21)
      ..write(obj.availableTo)
      ..writeByte(22)
      ..write(obj.notes)
      ..writeByte(23)
      ..write(obj.code)
      ..writeByte(24)
      ..write(obj.taskIds);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ResourceAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class ResourceTypeAdapter extends TypeAdapter<ResourceType> {
  @override
  final int typeId = 5;

  @override
  ResourceType read(BinaryReader reader) {
    switch (reader.readByte()) {
      case 0:
        return ResourceType.member;
      case 1:
        return ResourceType.backup;
      default:
        return ResourceType.member;
    }
  }

  @override
  void write(BinaryWriter writer, ResourceType obj) {
    switch (obj) {
      case ResourceType.member:
        writer.writeByte(0);
        break;
      case ResourceType.backup:
        writer.writeByte(1);
        break;
    }
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ResourceTypeAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
