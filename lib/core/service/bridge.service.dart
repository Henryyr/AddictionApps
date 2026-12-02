import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:addictionapps/core/constant/appkeys.constant.dart';
import 'package:addictionapps/core/model/alert.enum.dart';
import 'package:addictionapps/core/model/alert.model.dart';
import 'package:addictionapps/core/model/lock_schedule.model.dart';

class Bridge {
  static const _channel = MethodChannel(AppKeys.methodChannel);

  static AlertModel? _parseAlertPayload(dynamic raw) {
    if (raw is String) return AlertModel.byId(raw);
    if (raw is Map) {
      final id = raw['alertId'] as String?;
      if (id == null) return null;
      final customTitle = raw['title'] as String?;
      return AlertModel.byId(id).copyWith(title: customTitle);
    }
    return null;
  }

  static void listenNativeTrigger(void Function(AlertModel alert) onTrigger) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'triggerAlert') {
        final alert = _parseAlertPayload(call.arguments);
        if (alert != null) onTrigger(alert);
      }
    });
  }

  static void clearNativeTrigger() {
    _channel.setMethodCallHandler(null);
  }

  static Future<AlertModel?> getInitialAlert() async {
    final raw = await _channel.invokeMethod<dynamic>('getInitialAlertId');
    return _parseAlertPayload(raw);
  }

  static Future<void> openUsageStatsSettings() =>
      _channel.invokeMethod('openUsageStatsSettings');

  static Future<void> openOverlaySettings() =>
      _channel.invokeMethod('openOverlaySettings');

  static Future<void> openExactAlarmSettings() =>
      _channel.invokeMethod('openExactAlarmSettings');

  static Future<void> openBatteryOptimizationSettings() =>
      _channel.invokeMethod('openBatteryOptimizationSettings');

  static Future<void> openAppDetailsSettings() =>
      _channel.invokeMethod('openAppDetailsSettings');

  static Future<bool> startUrlVpn() async {
    try {
      final ok = await _channel.invokeMethod<bool>('startUrlVpn');
      return ok ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<bool> stopUrlVpn() async {
    try {
      final ok = await _channel.invokeMethod<bool>('stopUrlVpn');
      return ok ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<bool> setLockMonitorEnabled(bool enabled) async {
    try {
      final running = await _channel.invokeMethod<bool>(
        'setLockMonitorEnabled',
        {'enabled': enabled},
      );
      return running ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<bool> showSystemOverlay(AlertModel alert) async {
    try {
      final shown = await _channel.invokeMethod<bool>('showSystemOverlay', {
        'alertId': alert.id,
        'title': alert.title,
        'message': alert.message,
        'requiredPhrase': alert.requiredPhrase,
        'hasTimer': alert.lockDurationMinutes != null,
      });
      return shown ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<void> moveToBackground() async {
    try {
      await _channel.invokeMethod('moveToBackground');
    } on MissingPluginException {
      // Ignore in widget tests
    }
  }

  static Future<bool> authenticateDevice() async {
    try {
      final ok = await _channel.invokeMethod<bool>('authenticateDevice');
      return ok ?? false;
    } on MissingPluginException {
      return true;
    }
  }

  static Future<
      ({
        bool hasPlugin,
        bool usageStats,
        bool overlay,
        bool vpnActive,
        bool exactAlarm,
        bool batteryUnrestricted,
      })> getPermissionStatus() async {
    try {
      final res =
          await _channel.invokeMapMethod<String, dynamic>('getPermissionStatus');
      return (
        hasPlugin: true,
        usageStats: (res?['usageStats'] as bool?) ?? false,
        overlay: (res?['overlay'] as bool?) ?? false,
        vpnActive: (res?['vpnActive'] as bool?) ?? false,
        exactAlarm: (res?['exactAlarm'] as bool?) ?? true,
        batteryUnrestricted: (res?['batteryUnrestricted'] as bool?) ?? true,
      );
    } on MissingPluginException {
      return (
        hasPlugin: false,
        usageStats: false,
        overlay: false,
        vpnActive: false,
        exactAlarm: true,
        batteryUnrestricted: true,
      );
    }
  }

  static Future<bool> isAntiSmokeActive() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(AppKeys.antiSmokeActive) ?? false;
  }

  static Future<void> setAntiSmokeActive(bool active) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppKeys.antiSmokeActive, active);
  }

  static Future<bool> isShalatActive() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(AppKeys.shalatActive) ?? false;
  }

  static Future<void> setShalatActive(bool active) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppKeys.shalatActive, active);
  }

  // --- FITUR 1: DYNAMIC URL BLOCKER ---
  static Future<List<String>> getBlockedUrls() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(AppKeys.blockedUrls) ?? '[]';
    return List<String>.from(jsonDecode(raw));
  }

  static Future<void> saveBlockedUrls(List<String> urls) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppKeys.blockedUrls, jsonEncode(urls));
  }

  // --- FITUR 2: PHONE LOCK MANUAL & MULTI-JADWAL ---
  static Future<void> lockPhoneNow(int minutes) async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getInt(AppKeys.lockUntilMillis) ?? 0;
    final next =
        DateTime.now().add(Duration(minutes: minutes)).millisecondsSinceEpoch;
    await prefs.setInt(AppKeys.lockUntilMillis, next > existing ? next : existing);
  }

  static Future<List<LockSchedule>> getLockSchedules() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(AppKeys.lockSchedules) ?? '[]';
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => LockSchedule.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  static Future<void> saveLockSchedules(List<LockSchedule> schedules) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(schedules.map((e) => e.toJson()).toList());
    await prefs.setString(AppKeys.lockSchedules, encoded);
  }

  static Future<List<LockSchedule>> addLockSchedule({
    required int hour,
    required int minute,
    required int durationMinutes,
  }) async {
    final schedules = await getLockSchedules();
    final id = 1000 +
        (schedules.isEmpty
            ? 1
            : schedules.map((s) => s.id).reduce((a, b) => a > b ? a : b) - 999);
    final item = LockSchedule(
      id: id,
      hour: hour,
      minute: minute,
      durationMinutes: durationMinutes,
    );
    schedules.add(item);
    await saveLockSchedules(schedules);

    final alert = AlertModel.byType(AlertType.phoneLock)
        .copyWith(lockDurationMinutes: durationMinutes);
    await scheduleAlert(
      requestCode: item.id,
      triggerAt: item.nextTriggerTime(),
      alert: alert,
      repeatDaily: true,
    );
    return schedules;
  }

  static Future<List<LockSchedule>> removeLockSchedule(int id) async {
    final schedules = await getLockSchedules();
    schedules.removeWhere((s) => s.id == id);
    await saveLockSchedules(schedules);
    await cancelAlert(id);
    return schedules;
  }

  // --- FITUR 3 & 4: EXTREME REMINDER ---
  static Future<void> setSleepHours({
    required int startHour,
    required int startMinute,
    required int endHour,
    required int endMinute,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(AppKeys.sleepStartMin, startHour * 60 + startMinute);
    await prefs.setInt(AppKeys.sleepEndMin, endHour * 60 + endMinute);
  }

  static Future<({int startMin, int endMin})> getSleepHours() async {
    final prefs = await SharedPreferences.getInstance();
    return (
      startMin: prefs.getInt(AppKeys.sleepStartMin) ?? 22 * 60,
      endMin: prefs.getInt(AppKeys.sleepEndMin) ?? 5 * 60,
    );
  }

  static Future<void> scheduleAlert({
    required int requestCode,
    required DateTime triggerAt,
    required AlertModel alert,
    bool repeatDaily = false,
    bool onlyWhenScreenOn = false,
    bool respectSleepHours = false,
    int randomMinMinutes = 0,
    int randomMaxMinutes = 0,
  }) async {
    await _channel.invokeMethod('scheduleExtremeAlarm', {
      'requestCode': requestCode,
      'triggerAtMillis': triggerAt.millisecondsSinceEpoch,
      'alertId': alert.id,
      'notifTitle': alert.title,
      'lockDurationMinutes': alert.lockDurationMinutes ?? 0,
      'repeatDaily': repeatDaily,
      'onlyWhenScreenOn': onlyWhenScreenOn,
      'respectSleepHours': respectSleepHours,
      'randomMinMinutes': randomMinMinutes,
      'randomMaxMinutes': randomMaxMinutes,
    });
  }

  static Future<void> cancelAlert(int requestCode) =>
      _channel.invokeMethod('cancelAlarm', {'requestCode': requestCode});
}
