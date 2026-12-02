import 'package:addictionapps/core/model/alert.model.dart';
import 'package:addictionapps/core/service/bridge.service.dart';
import 'package:addictionapps/features/overlay/extreme_overlay.feature.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Full-screen blocking overlay displayed when an alert is triggered.
class ExtremeOverlayScreen extends StatefulWidget {
  static bool isOpen = false;

  final AlertModel alert;
  final VoidCallback? onCompleted;

  const ExtremeOverlayScreen({
    super.key,
    required this.alert,
    this.onCompleted,
  });

  @override
  State<ExtremeOverlayScreen> createState() => _ExtremeOverlayScreenState();
}

class _ExtremeOverlayScreenState extends State<ExtremeOverlayScreen>
    with WidgetsBindingObserver {
  late final ExtremeOverlayFeature _feature;
  final _input = TextEditingController();

  @override
  void initState() {
    super.initState();
    ExtremeOverlayScreen.isOpen = true;
    WidgetsBinding.instance.addObserver(this);

    if (widget.alert.lockDurationMinutes != null) {
      Bridge.setLockMonitorEnabled(true);
    }

    _feature = ExtremeOverlayFeature(alert: widget.alert)..init();
    if (widget.alert.requiredPhrase != null) {
      _input.addListener(_onInputChanged);
    }
  }

  void _onInputChanged() => _feature.onPhraseChanged(_input.text);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _feature.onLifecycleChanged(state);
  }

  Future<void> _debugForceFinish() async {
    await _feature.debugForceFinish();
    if (!mounted) return;
    _finishAndClose();
  }

  void _finishAndClose() {
    widget.onCompleted?.call();
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    ExtremeOverlayScreen.isOpen = false;
    WidgetsBinding.instance.removeObserver(this);
    _input.removeListener(_onInputChanged);
    _input.dispose();
    _feature.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final alert = widget.alert;
    return ListenableBuilder(
      listenable: _feature,
      builder: (context, _) {
        final remaining = _feature.remainingSeconds;
        return PopScope(
          canPop: _feature.canDismiss,
          child: Scaffold(
            backgroundColor: alert.accentColor.withValues(alpha: 0.15),
            body: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(alert.icon, size: 88, color: alert.accentColor),
                    const SizedBox(height: 16),
                    Text(
                      alert.title,
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        color: alert.accentColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(alert.message, textAlign: TextAlign.center),
                    const SizedBox(height: 24),
                    if (remaining > 0) ...[
                      Text(
                        _feature.formattedRemaining,
                        style: const TextStyle(
                          fontSize: 48,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Text('HP terkunci hingga waktu habis'),
                      const SizedBox(height: 24),
                    ],
                    if (alert.requiredPhrase != null) ...[
                      Text(
                        'Ketik persis:\n"${alert.requiredPhrase}"',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _input,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          hintText: 'Ketik di sini...',
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed:
                            _feature.canDismiss ? _finishAndClose : null,
                        child: Text(remaining > 0 ? 'Terkunci...' : 'Selesai'),
                      ),
                    ),
                    if (kDebugMode) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _debugForceFinish,
                          icon: const Icon(Icons.bug_report),
                          label: const Text('Debug: Selesaikan Langsung'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
