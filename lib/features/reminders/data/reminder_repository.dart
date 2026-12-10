import 'package:drift/drift.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/services/notification_service.dart';

/// Hasil pergeseran reminder di DB. Notifikasi diproses SETELAH commit.
class ReminderRollover {
  final int reminderId;
  final String title;
  final String vehicleName;
  final int? nextOdometer;
  final DateTime? nextDate;
  final bool completed;

  const ReminderRollover({
    required this.reminderId,
    required this.title,
    required this.vehicleName,
    required this.nextOdometer,
    required this.nextDate,
    required this.completed,
  });
}

class ReminderRepository {
  final AppDatabase _db;
  final NotificationService _notifications;

  ReminderRepository(this._db, this._notifications);

  Stream<List<Reminder>> watchByVehicle(int vehicleId) =>
      (_db.select(_db.reminders)
            ..where((t) => t.vehicleId.equals(vehicleId))
            ..orderBy([
              (t) => OrderingTerm.asc(t.isCompleted),
              (t) => OrderingTerm.asc(t.nextDueDate),
              (t) => OrderingTerm.asc(t.nextDueOdometer),
            ]))
          .watch();

  /// Reminder aktif terdekat (untuk dashboard).
  Stream<List<Reminder>> watchPending(int vehicleId) =>
      (_db.select(_db.reminders)..where(
            (t) => t.vehicleId.equals(vehicleId) & t.isCompleted.equals(false),
          ))
          .watch();

  static bool isRecurring(Reminder r) =>
      r.intervalKm != null ||
      r.intervalDays != null ||
      r.intervalMonths != null;

  /// Tambah [months] bulan kalender; tanggal dijepit ke akhir bulan
  /// (31 Jan + 1 bulan = 28/29 Feb).
  static DateTime addMonths(DateTime d, int months) {
    final total = d.year * 12 + (d.month - 1) + months;
    final y = total ~/ 12;
    final m = total % 12 + 1;
    final last = DateTime(y, m + 1, 0).day;
    return DateTime(y, m, d.day > last ? last : d.day);
  }

  /// Menghitung jatuh tempo berikutnya untuk reminder BERULANG.
  static ({int? odometer, DateTime? date}) computeNext({
    required String triggerType,
    required int? intervalKm,
    required int? intervalDays,
    int? intervalMonths,
    required int baseOdometer,
    required DateTime baseDate,
  }) {
    final useKm =
        triggerType == TriggerType.odometer || triggerType == TriggerType.both;
    final useDays =
        triggerType == TriggerType.date || triggerType == TriggerType.both;
    return (
      odometer: useKm && intervalKm != null ? baseOdometer + intervalKm : null,
      date: !useDays
          ? null
          : intervalMonths != null
          ? addMonths(baseDate, intervalMonths)
          : intervalDays != null
          ? baseDate.add(Duration(days: intervalDays))
          : null,
    );
  }

  /// Membuat reminder.
  /// - [recurring] true: wajib interval sesuai [triggerType]; target dihitung
  ///   dari servis terakhir (atau odometer/tanggal saat ini).
  /// - [recurring] false (sekali pakai): wajib target langsung
  ///   ([targetOdometer] dan/atau [targetDate]); setelah ditandai selesai
  ///   tidak berulang.
  Future<int> create({
    required int vehicleId,
    required String title,
    required String triggerType,
    required bool recurring,
    int? intervalKm,
    int? intervalDays,
    int? intervalMonths,
    int? lastDoneOdometer,
    DateTime? lastDoneDate,
    int? targetOdometer,
    DateTime? targetDate,
  }) async {
    final needsKm = triggerType != TriggerType.date;
    final needsDays = triggerType != TriggerType.odometer;

    final vehicle = await (_db.select(
      _db.vehicles,
    )..where((t) => t.id.equals(vehicleId))).getSingle();

    int? nextOdo;
    DateTime? nextDate;

    if (recurring) {
      if (needsKm && (intervalKm == null || intervalKm <= 0)) {
        throw ArgumentError('Interval KM wajib diisi (> 0).');
      }
      final hasPeriod =
          (intervalMonths != null && intervalMonths > 0) ||
          (intervalDays != null && intervalDays > 0);
      if (needsDays && !hasPeriod) {
        throw ArgumentError('Periode (bulan/tahun) wajib diisi (> 0).');
      }
      final next = computeNext(
        triggerType: triggerType,
        intervalKm: intervalKm,
        intervalDays: intervalDays,
        intervalMonths: intervalMonths,
        baseOdometer: lastDoneOdometer ?? vehicle.currentOdometer,
        baseDate: lastDoneDate ?? DateTime.now(),
      );
      nextOdo = next.odometer;
      nextDate = next.date;
    } else {
      if (needsKm && (targetOdometer == null || targetOdometer <= 0)) {
        throw ArgumentError('Target odometer wajib diisi (> 0).');
      }
      if (needsDays && targetDate == null) {
        throw ArgumentError('Tanggal target wajib diisi.');
      }
      nextOdo = needsKm ? targetOdometer : null;
      nextDate = needsDays ? targetDate : null;
    }

    final id = await _db
        .into(_db.reminders)
        .insert(
          RemindersCompanion.insert(
            vehicleId: vehicleId,
            title: title,
            triggerType: triggerType,
            intervalKm: Value(recurring ? intervalKm : null),
            intervalDays: Value(recurring ? intervalDays : null),
            intervalMonths: Value(recurring ? intervalMonths : null),
            lastDoneOdometer: Value(lastDoneOdometer),
            lastDoneDate: Value(lastDoneDate),
            nextDueOdometer: Value(nextOdo),
            nextDueDate: Value(nextDate),
          ),
        );

    await _schedule(id, title, vehicle.name, nextOdo, nextDate);
    await checkOdometerReminders(vehicleId);
    return id;
  }

  Future<void> _schedule(
    int id,
    String title,
    String vehicleName,
    int? nextOdo,
    DateTime? nextDate,
  ) async {
    if (nextDate == null) return;
    await _notifications.scheduleDateReminder(
      reminderId: id,
      title: 'Waktunya $title ($vehicleName)',
      body: nextOdo != null
          ? 'Jatuh tempo atau target $nextOdo KM.'
          : 'Jadwal perawatan kendaraanmu sudah tiba.',
      dueDate: nextDate,
    );
  }

  /// Menandai selesai tanpa mencatat servis (mis. reminder sekali pakai).
  /// Reminder berulang tetap bergeser dari odometer/tanggal saat ini.
  Future<void> markDone(int reminderId) async {
    final reminder = await (_db.select(
      _db.reminders,
    )..where((t) => t.id.equals(reminderId))).getSingle();
    final vehicle = await (_db.select(
      _db.vehicles,
    )..where((t) => t.id.equals(reminder.vehicleId))).getSingle();
    final rollover = await _db.transaction(
      () => rolloverInTransaction(
        reminderId: reminderId,
        vehicleId: reminder.vehicleId,
        completedOdometer: vehicle.currentOdometer,
        completedDate: DateTime.now(),
      ),
    );
    await applyRollover(rollover);
  }

  Future<void> delete(int reminderId) async {
    await (_db.delete(
      _db.reminders,
    )..where((t) => t.id.equals(reminderId))).go();
    await _notifications.cancelReminder(reminderId);
  }

  /// Hanya menyentuh DB. Aman dipanggil di dalam transaksi pemanggil.
  /// Mengembalikan null bila reminder tidak ada atau milik kendaraan lain.
  Future<ReminderRollover?> rolloverInTransaction({
    required int reminderId,
    required int vehicleId,
    required int completedOdometer,
    required DateTime completedDate,
  }) async {
    final reminder = await (_db.select(
      _db.reminders,
    )..where((t) => t.id.equals(reminderId))).getSingleOrNull();
    if (reminder == null || reminder.vehicleId != vehicleId) return null;

    final next = computeNext(
      triggerType: reminder.triggerType,
      intervalKm: reminder.intervalKm,
      intervalDays: reminder.intervalDays,
      intervalMonths: reminder.intervalMonths,
      baseOdometer: completedOdometer,
      baseDate: completedDate,
    );
    final recurring = next.odometer != null || next.date != null;

    await (_db.update(
      _db.reminders,
    )..where((t) => t.id.equals(reminderId))).write(
      RemindersCompanion(
        lastDoneOdometer: Value(completedOdometer),
        lastDoneDate: Value(completedDate),
        // Sekali pakai: target lama dipertahankan sebagai catatan.
        nextDueOdometer: recurring
            ? Value(next.odometer)
            : const Value.absent(),
        nextDueDate: recurring ? Value(next.date) : const Value.absent(),
        odometerAlertSent: const Value(false),
        isCompleted: Value(!recurring),
      ),
    );

    final vehicle = await (_db.select(
      _db.vehicles,
    )..where((t) => t.id.equals(vehicleId))).getSingle();

    return ReminderRollover(
      reminderId: reminderId,
      title: reminder.title,
      vehicleName: vehicle.name,
      nextOdometer: next.odometer,
      nextDate: next.date,
      completed: !recurring,
    );
  }

  /// Dipanggil SETELAH transaksi commit.
  Future<void> applyRollover(ReminderRollover? r) async {
    if (r == null) return;
    await _notifications.cancelReminder(r.reminderId);
    if (!r.completed) {
      await _schedule(
        r.reminderId,
        r.title,
        r.vehicleName,
        r.nextOdometer,
        r.nextDate,
      );
    }
  }

  /// Panggil setelah odometer kendaraan naik (servis atau BBM).
  /// Setiap reminder hanya diberi notifikasi sekali (odometer_alert_sent).
  Future<void> checkOdometerReminders(
    int vehicleId, {
    int warningThresholdKm = AppConstants.odometerWarningKm,
  }) async {
    final vehicle = await (_db.select(
      _db.vehicles,
    )..where((t) => t.id.equals(vehicleId))).getSingleOrNull();
    if (vehicle == null) return;

    final pending =
        await (_db.select(_db.reminders)..where(
              (t) =>
                  t.vehicleId.equals(vehicleId) &
                  t.isCompleted.equals(false) &
                  t.odometerAlertSent.equals(false) &
                  t.nextDueOdometer.isNotNull(),
            ))
            .get();

    for (final r in pending) {
      final target = r.nextDueOdometer!;
      final remaining = target - vehicle.currentOdometer;
      if (remaining > warningThresholdKm) continue;

      final status = remaining <= 0
          ? 'Sudah melewati batas (${remaining.abs()} KM)!'
          : 'Tersisa $remaining KM lagi (target $target KM).';

      await _notifications.showOdometerAlert(
        reminderId: r.id,
        title: 'Pengingat Servis: ${r.title} (${vehicle.name})',
        body: status,
      );
      await (_db.update(_db.reminders)..where((t) => t.id.equals(r.id))).write(
        const RemindersCompanion(odometerAlertSent: Value(true)),
      );
    }
  }

  /// Panggil saat aplikasi dibuka dan setelah restore backup.
  Future<void> rescheduleAll() async {
    final rows =
        await (_db.select(_db.reminders).join([
              innerJoin(
                _db.vehicles,
                _db.vehicles.id.equalsExp(_db.reminders.vehicleId),
              ),
            ])..where(
              _db.reminders.isCompleted.equals(false) &
                  _db.reminders.nextDueDate.isNotNull(),
            ))
            .get();

    for (final row in rows) {
      final r = row.readTable(_db.reminders);
      final v = row.readTable(_db.vehicles);
      await _notifications.cancelReminder(r.id);
      await _schedule(r.id, r.title, v.name, r.nextDueOdometer, r.nextDueDate);
    }
  }
}
