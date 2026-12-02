import 'package:addictionapps/core/service/bridge.service.dart';
import 'package:flutter/foundation.dart';

/// State and native bridge logic for [PermissionBanner].
class PermissionBannerFeature extends ChangeNotifier {
  bool _usageStatsOn = false;
  bool _overlayOn = false;
  bool _vpnActive = false;
  bool _exactAlarmOn = true;
  bool _batteryUnrestricted = true;
  bool _hasPromptedSetup = false;
  bool _disposed = false;

  bool get usageStatsOn => _usageStatsOn;
  bool get overlayOn => _overlayOn;
  bool get vpnActive => _vpnActive;
  bool get exactAlarmOn => _exactAlarmOn;
  bool get batteryUnrestricted => _batteryUnrestricted;

  bool get hasMissingCriticalPermissions =>
      !_usageStatsOn ||
      !_overlayOn ||
      !_batteryUnrestricted ||
      !_exactAlarmOn;

  /// Fetches permission status and returns `true` if a first-launch setup
  /// prompt should be shown to the user.
  Future<bool> refreshStatus() async {
    final status = await Bridge.getPermissionStatus();
    if (_disposed) return false;
    _usageStatsOn = status.usageStats;
    _overlayOn = status.overlay;
    _vpnActive = status.vpnActive;
    _exactAlarmOn = status.exactAlarm;
    _batteryUnrestricted = status.batteryUnrestricted;
    notifyListeners();

    if (status.hasPlugin &&
        !_hasPromptedSetup &&
        hasMissingCriticalPermissions) {
      _hasPromptedSetup = true;
      return true;
    }
    return false;
  }

  Future<void> openUsageStatsSettings() => Bridge.openUsageStatsSettings();

  Future<void> openOverlaySettings() => Bridge.openOverlaySettings();

  Future<void> openBatteryOptimizationSettings() =>
      Bridge.openBatteryOptimizationSettings();

  Future<void> openAppDetailsSettings() => Bridge.openAppDetailsSettings();

  /// Toggles the local DNS-only VPN filter on or off.
  Future<void> toggleUrlVpn() async {
    if (_vpnActive) {
      await Bridge.stopUrlVpn();
    } else {
      await Bridge.startUrlVpn();
    }
    await refreshStatus();
  }

  Future<void> openExactAlarmSettings() => Bridge.openExactAlarmSettings();

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
