import 'package:addictionapps/core/model/lock_schedule.model.dart';
import 'package:addictionapps/core/service/bridge.service.dart';
import 'package:adhan/adhan.dart';
import 'package:material_ui/material_ui.dart';

/// State and business logic for the main dashboard.
class DashboardFeature extends ChangeNotifier {
  static const double _defaultLat = -8.6500;
  static const double _defaultLng = 115.2167;

  List<String> _blockedUrls = [];
  List<LockSchedule> _lockSchedules = [];
  PrayerTimes? _prayerTimes;
  bool _disposed = false;

  List<String> get blockedUrls => List.unmodifiable(_blockedUrls);
  List<LockSchedule> get lockSchedules => List.unmodifiable(_lockSchedules);
  PrayerTimes? get prayerTimes => _prayerTimes;

  /// Loads persisted URLs, lock schedules, and today's prayer times.
  Future<void> loadInitialData() async {
    final urls = await Bridge.getBlockedUrls();
    final schedules = await Bridge.getLockSchedules();
    final coords = Coordinates(_defaultLat, _defaultLng);
    final params = CalculationMethod.singapore.getParameters()
      ..madhab = Madhab.shafi;

    if (_disposed) return;
    _blockedUrls = urls;
    _lockSchedules = schedules;
    _prayerTimes = PrayerTimes.today(coords, params);
    notifyListeners();

    final shalatActive = await Bridge.isShalatActive();
    await Bridge.setLockMonitorEnabled(schedules.isNotEmpty || shalatActive);
  }

  /// Adds [url] to the blocked list and persists the change.
  Future<void> addUrl(String url) async {
    _blockedUrls = [..._blockedUrls, url];
    notifyListeners();
    await Bridge.saveBlockedUrls(_blockedUrls);
    await Bridge.startUrlVpn();
  }

  /// Removes [url] from the blocked list and persists the change.
  Future<void> removeUrl(String url) async {
    _blockedUrls = _blockedUrls.where((item) => item != url).toList();
    notifyListeners();
    await Bridge.saveBlockedUrls(_blockedUrls);
  }

  /// Replaces [oldUrl] with [newUrl] if valid and not duplicated.
  Future<void> editUrl(String oldUrl, String newUrl) async {
    final idx = _blockedUrls.indexOf(oldUrl);
    if (idx == -1 || _blockedUrls.contains(newUrl)) return;
    final updated = [..._blockedUrls];
    updated[idx] = newUrl;
    _blockedUrls = updated;
    notifyListeners();
    await Bridge.saveBlockedUrls(_blockedUrls);
  }

  /// Persists and schedules a daily phone lock at [time] for [durationMinutes].
  Future<void> addSchedule(TimeOfDay time, int durationMinutes) async {
    final updated = await Bridge.addLockSchedule(
      hour: time.hour,
      minute: time.minute,
      durationMinutes: durationMinutes,
    );
    if (_disposed) return;
    _lockSchedules = updated;
    notifyListeners();
    await Bridge.setLockMonitorEnabled(true);
  }

  /// Removes [item] from persisted schedules and cancels its alarm.
  Future<void> removeSchedule(LockSchedule item) async {
    final updated = await Bridge.removeLockSchedule(item.id);
    if (_disposed) return;
    _lockSchedules = updated;
    notifyListeners();
    final shalatActive = await Bridge.isShalatActive();
    await Bridge.setLockMonitorEnabled(updated.isNotEmpty || shalatActive);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
