import 'package:addictionapps/core/model/alert.enum.dart';
import 'package:addictionapps/core/model/alert.model.dart';
import 'package:addictionapps/core/service/bridge.service.dart';
import 'package:addictionapps/core/widget/overlay.widget.dart';
import 'package:addictionapps/features/dashboard.feature.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AddictionApp());
}

class AddictionApp extends StatefulWidget {
  const AddictionApp({super.key});

  @override
  State<AddictionApp> createState() => _AddictionAppState();
}

class _AddictionAppState extends State<AddictionApp> {
  final _navKey = GlobalKey<NavigatorState>();
  final List<AlertModel> _alertQueue = [];
  AlertType? _activeType;

  @override
  void initState() {
    super.initState();
    Bridge.listenNativeTrigger(_enqueueOrOpenAlert);
    Bridge.getInitialAlert().then((alert) {
      if (alert != null) _enqueueOrOpenAlert(alert);
    });
  }

  @override
  void dispose() {
    Bridge.clearNativeTrigger();
    super.dispose();
  }

  int _priority(AlertType type) {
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

  void _enqueueOrOpenAlert(AlertModel alert) {
    if (ExtremeOverlayScreen.isOpen) {
      if (_activeType == alert.type) return;
      final alreadyQueued = _alertQueue.any((e) => e.type == alert.type);
      if (!alreadyQueued) {
        _alertQueue.add(alert);
        _alertQueue.sort(
          (a, b) => _priority(b.type).compareTo(_priority(a.type)),
        );
      }
      return;
    }
    _showAlert(alert);
  }

  Future<void> _showAlert(AlertModel alert) async {
    _activeType = alert.type;
    var completed = false;
    await _navKey.currentState?.push(
      MaterialPageRoute(
        builder: (_) => ExtremeOverlayScreen(
          alert: alert,
          onCompleted: () => completed = true,
        ),
      ),
    );
    _activeType = null;

    if (_alertQueue.isNotEmpty) {
      final next = _alertQueue.removeAt(0);
      _showAlert(next);
    } else if (completed) {
      await Bridge.moveToBackground();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navKey,
      theme: ThemeData.dark(useMaterial3: true),
      home: const DashboardScreen(),
    );
  }
}
