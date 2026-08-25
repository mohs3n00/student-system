import 'dart:io';

void main() {
  final file = File('lib/src/local/database/app_database.g.dart');
  var content = file.readAsStringSync();

  // 1. DataClass fields
  content = content.replaceAll(
    'final String? grade;',
    'final String? grade;\n  final String? stage;\n  final String? track;\n  final String? academicYear;',
  );

  // 2. DataClass constructor
  content = content.replaceAll(
    'this.grade,',
    'this.grade,\n    this.stage,\n    this.track,\n    this.academicYear,',
  );

  // 3. fromJson
  content = content.replaceAll(
    "grade: serializer.fromJson<String?>(json['grade']),",
    "grade: serializer.fromJson<String?>(json['grade']),\n      stage: serializer.fromJson<String?>(json['stage']),\n      track: serializer.fromJson<String?>(json['track']),\n      academicYear: serializer.fromJson<String?>(json['academicYear']),",
  );

  // 4. toJson
  content = content.replaceAll(
    "'grade': serializer.toJson<String?>(grade),",
    "'grade': serializer.toJson<String?>(grade),\n      'stage': serializer.toJson<String?>(stage),\n      'track': serializer.toJson<String?>(track),\n      'academicYear': serializer.toJson<String?>(academicYear),",
  );

  // 5. copyWith
  content = content.replaceAll(
    'Value<String?> grade = const Value.absent(),',
    'Value<String?> grade = const Value.absent(),\n    Value<String?> stage = const Value.absent(),\n    Value<String?> track = const Value.absent(),\n    Value<String?> academicYear = const Value.absent(),',
  );
  content = content.replaceAll(
    'grade: grade.present ? grade.value : this.grade,',
    'grade: grade.present ? grade.value : this.grade,\n      stage: stage.present ? stage.value : this.stage,\n      track: track.present ? track.value : this.track,\n      academicYear: academicYear.present ? academicYear.value : this.academicYear,',
  );

  // 6. toColumns
  content = content.replaceAll(
    "if (!nullToAbsent || grade != null) {\n      map['grade'] = Variable<String>(grade);\n    }",
    "if (!nullToAbsent || grade != null) {\n      map['grade'] = Variable<String>(grade);\n    }\n    if (!nullToAbsent || stage != null) {\n      map['stage'] = Variable<String>(stage);\n    }\n    if (!nullToAbsent || track != null) {\n      map['track'] = Variable<String>(track);\n    }\n    if (!nullToAbsent || academicYear != null) {\n      map['academic_year'] = Variable<String>(academicYear);\n    }",
  );

  // 7. Companion fields
  content = content.replaceAll(
    'final Value<String?> grade;',
    'final Value<String?> grade;\n  final Value<String?> stage;\n  final Value<String?> track;\n  final Value<String?> academicYear;',
  );
  content = content.replaceAll(
    'this.grade = const Value.absent(),',
    'this.grade = const Value.absent(),\n    this.stage = const Value.absent(),\n    this.track = const Value.absent(),\n    this.academicYear = const Value.absent(),',
  );

  // 8. Companion toColumns
  content = content.replaceAll(
    "if (grade.present) {\n      map['grade'] = Variable<String>(grade.value);\n    }",
    "if (grade.present) {\n      map['grade'] = Variable<String>(grade.value);\n    }\n    if (stage.present) {\n      map['stage'] = Variable<String>(stage.value);\n    }\n    if (track.present) {\n      map['track'] = Variable<String>(track.value);\n    }\n    if (academicYear.present) {\n      map['academic_year'] = Variable<String>(academicYear.value);\n    }",
  );

  // 9. Table columns
  content = content.replaceAll(
    "late final GeneratedColumn<String> grade = GeneratedColumn<String>(\n      'grade', aliasedName, true,\n      type: DriftSqlType.string, requiredDuringInsert: false);",
    "late final GeneratedColumn<String> grade = GeneratedColumn<String>(\n      'grade', aliasedName, true,\n      type: DriftSqlType.string, requiredDuringInsert: false);\n  late final GeneratedColumn<String> stage = GeneratedColumn<String>(\n      'stage', aliasedName, true,\n      type: DriftSqlType.string, requiredDuringInsert: false);\n  late final GeneratedColumn<String> track = GeneratedColumn<String>(\n      'track', aliasedName, true,\n      type: DriftSqlType.string, requiredDuringInsert: false);\n  late final GeneratedColumn<String> academicYear = GeneratedColumn<String>(\n      'academic_year', aliasedName, true,\n      type: DriftSqlType.string, requiredDuringInsert: false);",
  );

  // 10. Table $columns
  content = content.replaceAll(
    'grade,',
    'grade,\n    stage,\n    track,\n    academicYear,',
  );

  // 11. map
  content = content.replaceAll(
    "grade: attachedDatabase.typeMapping\n          .read(DriftSqlType.string, data['\${effectivePrefix}grade']),",
    "grade: attachedDatabase.typeMapping\n          .read(DriftSqlType.string, data['\${effectivePrefix}grade']),\n      stage: attachedDatabase.typeMapping\n          .read(DriftSqlType.string, data['\${effectivePrefix}stage']),\n      track: attachedDatabase.typeMapping\n          .read(DriftSqlType.string, data['\${effectivePrefix}track']),\n      academicYear: attachedDatabase.typeMapping\n          .read(DriftSqlType.string, data['\${effectivePrefix}academic_year']),",
  );

  file.writeAsStringSync(content);
  print('Done patching app_database.g.dart!');
}
