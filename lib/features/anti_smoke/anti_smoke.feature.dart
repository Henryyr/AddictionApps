import 'dart:math';

import 'package:addictionapps/core/helper/time_format.helper.dart';
import 'package:addictionapps/core/model/alert.enum.dart';
import 'package:addictionapps/core/model/alert.model.dart';
import 'package:addictionapps/core/service/bridge.service.dart';
import 'package:material_ui/material_ui.dart';

/// Business logic for the Extreme Anti-Smoke random reminder module.
class AntiSmokeFeature extends ChangeNotifier {
  static const int _requestCode = 201;

  TimeOfDay _sleepStart = const TimeOfDay(hour: 22, minute: 0);
  TimeOfDay _sleepEnd = const TimeOfDay(hour: 5, minute: 0);
  bool _isActive = false;
  bool _disposed = false;

  TimeOfDay get sleepStart => _sleepStart;
  TimeOfDay get sleepEnd => _sleepEnd;
  bool get isActive => _isActive;

  /// Loads persisted sleep hours and active state.
  Future<void> loadState() async {
    final sleep = await Bridge.getSleepHours();
    final active = await Bridge.isAntiSmokeActive();
    if (_disposed) return;

    _sleepStart = TimeOfDay(
      hour: sleep.startMin ~/ 60,
      minute: sleep.startMin % 60,
    );
    _sleepEnd = TimeOfDay(
      hour: sleep.endMin ~/ 60,
      minute: sleep.endMin % 60,
    );
    _isActive = active;
    notifyListeners();
  }

  /// Updates sleep start or end time and persists both values.
  Future<String> updateSleepTime({
    required bool isStart,
    required TimeOfDay picked,
  }) async {
    if (isStart) {
      _sleepStart = picked;
    } else {
      _sleepEnd = picked;
    }
    notifyListeners();

    await Bridge.setSleepHours(
      startHour: _sleepStart.hour,
      startMinute: _sleepStart.minute,
      endHour: _sleepEnd.hour,
      endMinute: _sleepEnd.minute,
    );
    return 'Jam tidur disimpan: ${formatTimeOfDay(_sleepStart)} - ${formatTimeOfDay(_sleepEnd)}';
  }

  /// Schedules a randomized Anti-Smoke reminder within [rawMin]..[rawMax] minutes.
  Future<String> scheduleRandomReminder({
    required String rawMin,
    required String rawMax,
  }) async {
    final minMins = max(1, int.tryParse(rawMin) ?? 45);
    final maxMins = max(minMins, int.tryParse(rawMax) ?? 150);
    final firstDelay = minMins == maxMins
        ? minMins
        : minMins + Random().nextInt(maxMins - minMins + 1);

    try {
      await Bridge.setSleepHours(
        startHour: _sleepStart.hour,
        startMinute: _sleepStart.minute,
        endHour: _sleepEnd.hour,
        endMinute: _sleepEnd.minute,
      );

      await Bridge.scheduleAlert(
        requestCode: _requestCode,
        triggerAt: DateTime.now().add(Duration(minutes: firstDelay)),
        alert: AlertModel.byType(AlertType.antiSmoke),
        onlyWhenScreenOn: true,
        respectSleepHours: true,
        randomMinMinutes: minMins,
        randomMaxMinutes: maxMins,
      );
      await Bridge.setAntiSmokeActive(true);

      if (!_disposed) {
        _isActive = true;
        notifyListeners();
      }
      return 'Anti-Smoke random AKTIF ($minMins–$maxMins m, alarm pertama ~$firstDelay m lagi).';
    } catch (e) {
      return 'Gagal menjadwalkan Anti-Smoke: $e';
    }
  }

  /// Cancels the active Anti-Smoke reminder and updates persisted state.
  Future<String> cancelRandomReminder() async {
    await Bridge.cancelAlert(_requestCode);
    await Bridge.setAntiSmokeActive(false);
    if (!_disposed) {
      _isActive = false;
      notifyListeners();
    }
    return 'Pengingat Anti-Smoke dimatikan.';
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
