import 'package:addictionapps/core/helper/time_format.helper.dart';
import 'package:addictionapps/core/model/alert.enum.dart';
import 'package:addictionapps/core/model/alert.model.dart';
import 'package:addictionapps/core/service/bridge.service.dart';
import 'package:adhan/adhan.dart';
import 'package:flutter/foundation.dart';

/// Business logic for the 5-daily prayer (Shalat) lock reminder module.
class ShalatFeature extends ChangeNotifier {
  static const List<int> _prayerRequestCodes = [101, 102, 103, 104, 105];

  bool _isActive = false;
  bool _disposed = false;

  bool get isActive => _isActive;

  /// Loads persisted Shalat reminder activation state.
  Future<void> loadState() async {
    final active = await Bridge.isShalatActive();
    if (_disposed) return;
    _isActive = active;
    notifyListeners();
  }

  /// Formats the 5 daily prayer times into a compact single-line summary.
  String? formatPrayerSummary(PrayerTimes? times) {
    if (times == null) return null;
    return 'Subuh: ${formatDateTime(times.fajr)} | '
        'Dzuhur: ${formatDateTime(times.dhuhr)} | '
        'Ashar: ${formatDateTime(times.asr)} | '
        'Maghrib: ${formatDateTime(times.maghrib)} | '
        'Isya: ${formatDateTime(times.isha)}';
  }

  /// Returns the Indonesian label for the upcoming prayer.
  String nextPrayerName(PrayerTimes? times) {
    if (times == null) return 'DZUHUR';
    switch (times.nextPrayer()) {
      case Prayer.fajr:
        return 'SUBUH';
      case Prayer.dhuhr:
        return 'DZUHUR';
      case Prayer.asr:
        return 'ASHAR';
      case Prayer.maghrib:
        return 'MAGHRIB';
      case Prayer.isha:
        return 'ISYA';
      default:
        return 'SUBUH';
    }
  }

  /// Schedules daily alarms for all 5 prayer times and returns a status message.
  Future<String?> schedule5Waktu(PrayerTimes? times, String rawDuration) async {
    if (times == null) return null;

    final lockMinutes = int.tryParse(rawDuration) ?? 10;
    final baseAlert = AlertModel.byType(AlertType.shalatNow).copyWith(
      lockDurationMinutes: lockMinutes,
    );

    final prayers = [
      (code: 101, name: 'SUBUH', time: times.fajr),
      (code: 102, name: 'DZUHUR', time: times.dhuhr),
      (code: 103, name: 'ASHAR', time: times.asr),
      (code: 104, name: 'MAGHRIB', time: times.maghrib),
      (code: 105, name: 'ISYA', time: times.isha),
    ];

    try {
      final now = DateTime.now();
      for (final p in prayers) {
        final trigger = p.time.isAfter(now)
            ? p.time
            : p.time.add(const Duration(days: 1));
        await Bridge.scheduleAlert(
          requestCode: p.code,
          triggerAt: trigger,
          alert: baseAlert.copyWith(title: 'WAKTUNYA SHALAT ${p.name}'),
          repeatDaily: true,
        );
      }
      await Bridge.setShalatActive(true);
      await Bridge.setLockMonitorEnabled(true);

      if (!_disposed) {
        _isActive = true;
        notifyListeners();
      }
      return 'Jadwal shalat 5 waktu AKTIF (kunci HP $lockMinutes menit).';
    } catch (e) {
      return 'Gagal mengaktifkan jadwal shalat: $e';
    }
  }

  /// Cancels all 5 daily prayer alarms and updates persisted state.
  Future<String> cancel5Waktu() async {
    try {
      for (final code in _prayerRequestCodes) {
        await Bridge.cancelAlert(code);
      }
      await Bridge.setShalatActive(false);

      final schedules = await Bridge.getLockSchedules();
      await Bridge.setLockMonitorEnabled(schedules.isNotEmpty);

      if (!_disposed) {
        _isActive = false;
        notifyListeners();
      }
      return 'Jadwal shalat 5 waktu dimatikan.';
    } catch (e) {
      return 'Gagal mematikan jadwal shalat: $e';
    }
  }

  /// Triggers an immediate Shalat lock for debug testing.
  Future<AlertModel> triggerDebugShalat(
    PrayerTimes? times,
    String rawDuration,
  ) async {
    final mins = int.tryParse(rawDuration) ?? 10;
    await Bridge.lockPhoneNow(mins);
    return AlertModel.byType(AlertType.shalatNow).copyWith(
      title: 'WAKTUNYA SHALAT ${nextPrayerName(times)}',
      lockDurationMinutes: mins,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
