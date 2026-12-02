import 'package:addictionapps/core/service/bridge.service.dart';
import 'package:flutter/widgets.dart';

/// Business logic for the Dynamic URL Blocker module.
class UrlBlockerFeature extends ChangeNotifier {
  bool _isListUnlocked = false;
  bool _disposed = false;

  bool get isListUnlocked => _isListUnlocked;

  /// Validates a new URL/keyword before adding it to [existingUrls].
  ({String? url, String? error}) validateNewUrl(
    String rawInput,
    List<String> existingUrls,
  ) {
    final url = rawInput.trim().toLowerCase();
    if (url.isEmpty) {
      return (url: null, error: 'Masukkan URL atau kata kunci dulu.');
    }
    if (existingUrls.contains(url)) {
      return (url: null, error: '"$url" sudah ada di daftar blokir.');
    }
    return (url: url, error: null);
  }

  /// Validates an edited URL/keyword against [oldUrl] and [existingUrls].
  ({String? url, String? error}) validateEditedUrl(
    String oldUrl,
    String rawInput,
    List<String> existingUrls,
  ) {
    final updated = rawInput.trim().toLowerCase();
    if (updated.isEmpty || updated == oldUrl) {
      return (url: null, error: null);
    }
    if (existingUrls.contains(updated)) {
      return (url: null, error: '"$updated" sudah ada di daftar.');
    }
    return (url: updated, error: null);
  }

  /// Authenticates via device credentials and unlocks the blocked URL list.
  Future<bool> unlockList() async {
    final ok = await Bridge.authenticateDevice();
    if (_disposed) return false;
    if (ok) {
      _isListUnlocked = true;
      notifyListeners();
    }
    return ok;
  }

  /// Hides the blocked URL list again.
  void lockList() {
    if (!_isListUnlocked) return;
    _isListUnlocked = false;
    notifyListeners();
  }

  /// Automatically locks the list when the app moves to the background.
  void onLifecycleChanged(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      lockList();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
