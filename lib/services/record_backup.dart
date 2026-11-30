import 'dart:convert';

import '../models/health_record.dart';
import '../models/weight_goal.dart';

/// Only the active profile's health data. Passwords and AI connection settings
/// are deliberately excluded from the portable backup format.
class RecordBackup {
  final List<HealthRecord> records;
  final double? height;
  final double? targetWeight;
  final WeightGoal? weightGoal;

  RecordBackup(
      {required this.records, this.height, this.targetWeight, this.weightGoal});

  String encode() => jsonEncode({
        'format': 'body-check-backup',
        'version': 1,
        'records': records.map((record) => record.toMap()).toList(),
        'height': height,
        'targetWeight': targetWeight,
        'weightGoal': weightGoal?.toMap(),
      });

  static RecordBackup decode(String text) {
    try {
      if (utf8.encode(text).length > 20 * 1024 * 1024) {
        throw const FormatException('백업 파일은 20MB 이하여야 합니다.');
      }
      final data = jsonDecode(text);
      if (data is! Map<String, dynamic> ||
          data['format'] != 'body-check-backup' ||
          data['version'] != 1 ||
          data['records'] is! List ||
          (data['records'] as List).length > 10000) {
        throw const FormatException('지원하는 바디체크 백업 파일이 아닙니다.');
      }
      final records = <HealthRecord>[];
      final ids = <String>{};
      for (final raw in data['records'] as List) {
        if (raw is! Map<String, dynamic>)
          throw const FormatException('기록 형식 오류');
        final record = HealthRecord.fromMap(raw);
        if (record.id.isEmpty ||
            record.id.length > 200 ||
            !ids.add(record.id) ||
            !record.weight.isFinite ||
            record.weight <= 0 ||
            record.date.year < 1900 ||
            record.date.year > 2200 ||
            !['good', 'normal', 'bad'].contains(record.mealStatus) ||
            [
              record.bodyFat,
              record.waist,
              record.sleepHours
            ].any((value) => value != null && (!value.isFinite || value < 0))) {
          throw const FormatException('올바르지 않거나 중복된 기록이 있습니다.');
        }
        records.add(record);
      }
      double? number(String key) {
        final value = data[key];
        if (value == null) return null;
        if (value is! num || !value.isFinite || value <= 0) {
          throw const FormatException('기본 정보 형식이 올바르지 않습니다.');
        }
        return value.toDouble();
      }

      final rawGoal = data['weightGoal'];
      final goal = rawGoal == null
          ? null
          : WeightGoal.fromMap(Map<String, dynamic>.from(rawGoal));
      if (goal != null &&
          WeightGoal.validateBase(
                  startWeight: goal.startWeight,
                  targetWeight: goal.targetWeight,
                  unit: goal.periodUnit,
                  periodCount: goal.periodCount) !=
              null) {
        throw const FormatException('목표 계획 형식이 올바르지 않습니다.');
      }
      return RecordBackup(
          records: records,
          height: number('height'),
          targetWeight: number('targetWeight'),
          weightGoal: goal);
    } on FormatException {
      rethrow;
    } catch (_) {
      // Never expose source health data in exception messages.
      throw const FormatException('백업 파일의 기록 형식을 확인해 주세요.');
    }
  }
}
