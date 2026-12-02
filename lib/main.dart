import 'package:addictionapps/core/model/alert.model.dart';
import 'package:addictionapps/core/service/bridge.service.dart';
import 'package:addictionapps/features/dashboard/dashboard.screen.dart';
import 'package:addictionapps/features/overlay/alert_queue.feature.dart';
import 'package:addictionapps/features/overlay/extreme_overlay.screen.dart';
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
  late final AlertQueueFeature _alertQueue;

  @override
  void initState() {
    super.initState();
    _alertQueue = AlertQueueFeature(
      onShowAlert: _showAlertScreen,
      isOverlayOpen: () => ExtremeOverlayScreen.isOpen,
    )..init();
  }

  Future<bool> _showAlertScreen(AlertModel alert) async {
    final shownNative = await Bridge.showSystemOverlay(alert);
    if (shownNative) return false;

    var completed = false;
    await _navKey.currentState?.push(
      MaterialPageRoute(
        builder: (_) => ExtremeOverlayScreen(
          alert: alert,
          onCompleted: () => completed = true,
        ),
      ),
    );
    return completed;
  }

  @override
  void dispose() {
    _alertQueue.dispose();
    super.dispose();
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
