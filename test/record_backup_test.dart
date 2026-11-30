import 'dart:convert';

import 'package:body_check/models/health_record.dart';
import 'package:body_check/providers/health_provider.dart';
import 'package:body_check/services/analysis_service.dart';
import 'package:body_check/services/record_backup.dart';
import 'package:body_check/services/storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

HealthRecord record(String id, double weight) => HealthRecord(
    id: id,
    date: DateTime(2026, 12, 1),
    weight: weight,
    mealStatus: 'normal',
    memo: '기록',
    photoBase64: 'cGhvdG8=');

void main() {
  test('backup retains records and photos, excludes credentials', () {
    final text =
        RecordBackup(records: [record('a', 75)], height: 170, targetWeight: 70)
            .encode();
    final parsed = RecordBackup.decode(text);
    expect(parsed.records.single.photoBase64, 'cGhvdG8=');
    expect(parsed.height, 170);
    expect(jsonDecode(text).keys, isNot(contains('password')));
  });
  test('invalid files and duplicate IDs fail before any write', () {
    expect(() => RecordBackup.decode('{broken'), throwsFormatException);
    expect(
        () =>
            RecordBackup.decode('{"format":"other","version":1,"records":[]}'),
        throwsFormatException);
    expect(
        () => RecordBackup.decode(
            RecordBackup(records: [record('a', 75), record('a', 76)]).encode()),
        throwsFormatException);
    expect(
        () => RecordBackup.decode(
            RecordBackup(records: [record('', -1)]).encode()),
        throwsFormatException);
  });
  test('import is idempotent, profile scoped and preserves existing records',
      () async {
    SharedPreferences.setMockInitialValues({});
    final storage = LocalStorageService();
    final provider = HealthProvider(
        storageService: storage, analysisService: MockAnalysisService());
    await provider.loadAllData();
    await provider.register('test-profile', 'test-pass');
    await provider.login('test-profile', 'test-pass');
    await provider.saveRecord(record('a', 75));
    final backup = RecordBackup.decode(
        RecordBackup(records: [record('a', 99), record('b', 74)]).encode());
    expect(await provider.importBackup(backup), 1);
    expect(await provider.importBackup(backup), 0);
    expect(provider.records.firstWhere((r) => r.id == 'a').weight, 75);
    storage.setActiveUser('another-profile');
    expect(await storage.loadRecords(), isEmpty);
  });
  test('import requires an active profile', () async {
    final p = HealthProvider(
        storageService: LocalStorageService(),
        analysisService: MockAnalysisService());
    await expectLater(
        p.importBackup(RecordBackup(records: [])), throwsStateError);
  });
  test('damaged original records remain intact when import is refused',
      () async {
    SharedPreferences.setMockInitialValues({
      'tester_health_records_key': ['broken-json']
    });
    final storage = LocalStorageService();
    await storage.init();
    storage.setActiveUser('tester');
    await expectLater(
        storage.mergeRecords([record('new', 75)]), throwsStateError);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('tester_health_records_key'), ['broken-json']);
  });
}
