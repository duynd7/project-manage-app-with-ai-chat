// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'days_off.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class DaysOffAdapter extends TypeAdapter<DaysOff> {
  @override
  final int typeId = 7;

  @override
  DaysOff read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return DaysOff(
      resourceId: fields[0] as String,
      dates: (fields[1] as List).cast<DateTime>(),
    );
  }

  @override
  void write(BinaryWriter writer, DaysOff obj) {
    writer
      ..writeByte(2)
      ..writeByte(0)
      ..write(obj.resourceId)
      ..writeByte(1)
      ..write(obj.dates);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DaysOffAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
