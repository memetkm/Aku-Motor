import 'package:aku_motor/features/maintenance/data/shared_preferences_maintenance_repository.dart';
import 'package:aku_motor/features/maintenance/domain/maintenance_record.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('CRUD catatan servis part tersimpan dan persisten', () async {
    final preferences = await SharedPreferences.getInstance();
    final firstSession = SharedPreferencesMaintenanceRepository(preferences);
    final created = await firstSession.create(
      MaintenanceDraft(
        motorId: 'motor-1',
        partType: 'Oli Mesin',
        lastReplacedAt: DateTime(2026, 9, 1),
        lastReplacedKilometer: 5000,
        notes: 'Oli MPX2 0.8L',
        photoUrl: 'receipt_photo://img_001',
      ),
    );

    final reopenedSession = SharedPreferencesMaintenanceRepository(
      await SharedPreferences.getInstance(),
    );
    expect((await reopenedSession.getAll()).single.id, created.id);
    expect((await reopenedSession.getAll()).single.partType, 'Oli Mesin');
    expect((await reopenedSession.getAll()).single.lastReplacedKilometer, 5000);
    expect((await reopenedSession.getAll()).single.photoUrl, 'receipt_photo://img_001');

    // Catat penggantian kedua untuk part yang sama — riwayat lama & fotonya tidak terhapus
    final secondReplacement = await reopenedSession.create(
      MaintenanceDraft(
        motorId: 'motor-1',
        partType: 'Oli Mesin',
        lastReplacedAt: DateTime(2026, 11, 1),
        lastReplacedKilometer: 8000,
        notes: 'Oli kedua',
        photoUrl: 'receipt_photo://img_002',
      ),
    );
    final historyAfterSecond = await reopenedSession.getAll();
    expect(historyAfterSecond.length, 2);
    expect(historyAfterSecond.first.id, secondReplacement.id);
    expect(historyAfterSecond.first.photoUrl, 'receipt_photo://img_002');
    expect(historyAfterSecond.last.id, created.id);
    expect(historyAfterSecond.last.photoUrl, 'receipt_photo://img_001');

    await reopenedSession.update(
      created.id,
      MaintenanceDraft(
        motorId: 'motor-1',
        partType: 'Oli Mesin',
        lastReplacedAt: DateTime(2026, 10, 1),
        lastReplacedKilometer: 7500,
        notes: 'Oli Shell Advance 10W-40',
        photoUrl: 'receipt_photo://img_updated',
      ),
    );
    final updatedRecord =
        (await reopenedSession.getAll()).firstWhere((r) => r.id == created.id);
    expect(updatedRecord.lastReplacedKilometer, 7500);
    expect(updatedRecord.photoUrl, 'receipt_photo://img_updated');

    await reopenedSession.delete(created.id);
    await reopenedSession.delete(secondReplacement.id);
    expect(await reopenedSession.getAll(), isEmpty);
  });
}

