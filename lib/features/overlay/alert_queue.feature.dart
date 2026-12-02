import 'package:addictionapps/core/model/alert.enum.dart';
import 'package:addictionapps/core/model/alert.model.dart';
import 'package:addictionapps/core/service/bridge.service.dart';

/// Coordinates native alert triggers and prioritizes queued overlays.
class AlertQueueFeature {
  final Future<bool> Function(AlertModel alert) onShowAlert;
  final bool Function() isOverlayOpen;

  final List<AlertModel> _queue = [];
  AlertType? _activeType;
  bool _disposed = false;

  AlertQueueFeature({
    required this.onShowAlert,
    required this.isOverlayOpen,
  });

  /// Starts listening for native triggers and checks for any launch alert.
  void init() {
    Bridge.listenNativeTrigger(enqueueOrOpen);
    Bridge.getInitialAlert().then((alert) {
      if (!_disposed && alert != null) {
        enqueueOrOpen(alert);
      }
    });
  }

  /// Cleans up native trigger listeners.
  void dispose() {
    _disposed = true;
    Bridge.clearNativeTrigger();
  }

  /// Returns the display priority for a given [AlertType].
  int priority(AlertType type) {
    switch (type) {
      case AlertType.shalatNow:
        return 4;
      case AlertType.phoneLock:
        return 3;
      case AlertType.antiSmoke:
        return 2;
      case AlertType.urlBlock:
        return 1;
    }
  }

  /// Enqueues [alert] if an overlay is already visible, or opens it immediately.
  void enqueueOrOpen(AlertModel alert) {
    if (isOverlayOpen()) {
      if (_activeType == alert.type) return;
      if (_activeType == AlertType.shalatNow &&
          alert.type == AlertType.phoneLock) {
        return;
      }
      final alreadyQueued = _queue.any((e) => e.type == alert.type);
      if (!alreadyQueued) {
        _queue.add(alert);
        _queue.sort((a, b) => priority(b.type).compareTo(priority(a.type)));
      }
      return;
    }
    _openAlert(alert);
  }

  Future<void> _openAlert(AlertModel alert) async {
    _activeType = alert.type;
    final completed = await onShowAlert(alert);
    _activeType = null;

    if (_disposed) return;
    if (_queue.isNotEmpty) {
      final next = _queue.removeAt(0);
      await _openAlert(next);
    } else if (completed) {
      await Bridge.moveToBackground();
    }
  }
}
