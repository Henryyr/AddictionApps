import 'dart:async';

import 'package:addictionapps/core/constant/appkeys.constant.dart';
import 'package:addictionapps/core/helper/time_format.helper.dart';
import 'package:addictionapps/core/model/alert.model.dart';
import 'package:addictionapps/core/service/bridge.service.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Business logic for [ExtremeOverlayScreen]: lock countdown, phrase matching,
/// lifecycle pause/resume, and debug bypass.
class ExtremeOverlayFeature extends ChangeNotifier {
  final AlertModel alert;

  Timer? _timer;
  int _lockUntilMillis = 0;
  int _remainingSeconds = 0;
  bool _phraseMatched;
  bool _debugBypass = false;
  bool _disposed = false;

  ExtremeOverlayFeature({required this.alert})
      : _phraseMatched = alert.requiredPhrase == null;

  int get remainingSeconds => _remainingSeconds;

  bool get canDismiss =>
      _debugBypass || (_remainingSeconds == 0 && _phraseMatched);

  String get formattedRemaining => formatCountdownSeconds(_remainingSeconds);

  /// Initializes lock countdown if [alert] specifies a lock duration.
  Future<void> init() async {
    if (alert.lockDurationMinutes != null) {
      await _initLockTimer();
    }
  }

  /// Updates phrase match state when the user types in the confirmation field.
  void onPhraseChanged(String input) {
    final requiredPhrase = alert.requiredPhrase;
    if (requiredPhrase == null) return;
    final match = input.trim().toLowerCase() == requiredPhrase.toLowerCase();
    if (match != _phraseMatched) {
      _phraseMatched = match;
      notifyListeners();
    }
  }

  /// Pauses the countdown timer in background and resyncs on resume.
  void onLifecycleChanged(AppLifecycleState state) {
    if (alert.lockDurationMinutes == null) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _timer?.cancel();
      _timer = null;
    } else if (state == AppLifecycleState.resumed) {
      _syncCountdownFromClock();
    }
  }

  Future<void> _initLockTimer() async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    final nowMillis = now.millisecondsSinceEpoch;
    var lockUntil = prefs.getInt(AppKeys.lockUntilMillis) ?? 0;

    if (lockUntil <= nowMillis) {
      final schedules = await Bridge.getLockSchedules();
      for (final s in schedules) {
        final startToday =
            DateTime(now.year, now.month, now.day, s.hour, s.minute);
        final endToday = startToday.add(Duration(minutes: s.durationMinutes));
        if (!now.isBefore(startToday) && now.isBefore(endToday)) {
          final endMillis = endToday.millisecondsSinceEpoch;
          if (endMillis > lockUntil) lockUntil = endMillis;
        }
        final startYesterday = startToday.subtract(const Duration(days: 1));
        final endYesterday =
            startYesterday.add(Duration(minutes: s.durationMinutes));
        if (!now.isBefore(startYesterday) && now.isBefore(endYesterday)) {
          final endMillis = endYesterday.millisecondsSinceEpoch;
          if (endMillis > lockUntil) lockUntil = endMillis;
        }
      }
    }

    if (_disposed) return;
    _lockUntilMillis = lockUntil;
    _syncCountdownFromClock();
  }

  void _syncCountdownFromClock() {
    _timer?.cancel();
    final nowMillis = DateTime.now().millisecondsSinceEpoch;
    if (_lockUntilMillis <= nowMillis) {
      if (_remainingSeconds != 0) {
        _remainingSeconds = 0;
        notifyListeners();
      }
      return;
    }

    _remainingSeconds = ((_lockUntilMillis - nowMillis) / 1000).ceil();
    notifyListeners();

    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_disposed) {
        t.cancel();
        return;
      }
      final rem =
          ((_lockUntilMillis - DateTime.now().millisecondsSinceEpoch) / 1000)
              .ceil();
      if (rem <= 0) {
        t.cancel();
        _remainingSeconds = 0;
        notifyListeners();
      } else if (rem != _remainingSeconds) {
        _remainingSeconds = rem;
        notifyListeners();
      }
    });
  }

  /// Forces the lock to end immediately in debug mode.
  Future<void> debugForceFinish() async {
    _timer?.cancel();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(AppKeys.lockUntilMillis, 0);
    await prefs.setInt(
      AppKeys.debugBypassUntilMillis,
      DateTime.now().add(const Duration(minutes: 2)).millisecondsSinceEpoch,
    );
    if (_disposed) return;
    _debugBypass = true;
    _lockUntilMillis = 0;
    _remainingSeconds = 0;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
