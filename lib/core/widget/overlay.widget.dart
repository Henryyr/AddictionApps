import 'dart:async';
import 'package:addictionapps/core/constant/appkeys.constant.dart';
import 'package:addictionapps/core/model/alert.model.dart';
import 'package:addictionapps/core/service/bridge.service.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  final _input = TextEditingController();
  Timer? _timer;
  int _lockUntilMillis = 0;
  int _remainingSeconds = 0;
  bool _phraseMatched = false;
  bool _debugBypass = false;

  @override
  void initState() {
    super.initState();
    ExtremeOverlayScreen.isOpen = true;
    WidgetsBinding.instance.addObserver(this);
    _phraseMatched = widget.alert.requiredPhrase == null;

    if (widget.alert.lockDurationMinutes != null) {
      _initLockTimer();
    }

    if (widget.alert.requiredPhrase != null) {
      _input.addListener(_onInputChanged);
    }
  }

  void _onInputChanged() {
    final match = _input.text.trim().toLowerCase() ==
        widget.alert.requiredPhrase!.toLowerCase();
    if (match != _phraseMatched) setState(() => _phraseMatched = match);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (widget.alert.lockDurationMinutes == null) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      // Stop ticking while screen is off / app is backgrounded to save battery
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

    if (!mounted) return;
    _lockUntilMillis = lockUntil;
    _syncCountdownFromClock();
  }

  void _syncCountdownFromClock() {
    _timer?.cancel();
    final nowMillis = DateTime.now().millisecondsSinceEpoch;
    if (_lockUntilMillis <= nowMillis) {
      if (_remainingSeconds != 0) setState(() => _remainingSeconds = 0);
      return;
    }

    setState(() {
      _remainingSeconds = ((_lockUntilMillis - nowMillis) / 1000).ceil();
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      final rem =
          ((_lockUntilMillis - DateTime.now().millisecondsSinceEpoch) / 1000)
              .ceil();
      if (rem <= 0) {
        t.cancel();
        setState(() => _remainingSeconds = 0);
      } else if (rem != _remainingSeconds) {
        setState(() => _remainingSeconds = rem);
      }
    });
  }

  bool get _canDismiss =>
      _debugBypass || (_remainingSeconds == 0 && _phraseMatched);

  Future<void> _debugForceFinish() async {
    _timer?.cancel();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(AppKeys.lockUntilMillis, 0);
    await prefs.setInt(
      AppKeys.debugBypassUntilMillis,
      DateTime.now().add(const Duration(minutes: 2)).millisecondsSinceEpoch,
    );
    if (!mounted) return;
    setState(() {
      _debugBypass = true;
      _lockUntilMillis = 0;
      _remainingSeconds = 0;
    });
    _finishAndClose();
  }

  void _finishAndClose() {
    widget.onCompleted?.call();
    Navigator.of(context).pop();
  }

  String _formatTime(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  void dispose() {
    ExtremeOverlayScreen.isOpen = false;
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _input.removeListener(_onInputChanged);
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.alert;
    return PopScope(
      canPop: _canDismiss,
      child: Scaffold(
        backgroundColor: a.accentColor.withValues(alpha: 0.15),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(a.icon, size: 88, color: a.accentColor),
                const SizedBox(height: 16),
                Text(
                  a.title,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: a.accentColor,
                  ),
                ),
                const SizedBox(height: 8),
                Text(a.message, textAlign: TextAlign.center),
                const SizedBox(height: 24),
                if (_remainingSeconds > 0) ...[
                  Text(
                    _formatTime(_remainingSeconds),
                    style: const TextStyle(
                      fontSize: 48,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Text('HP terkunci hingga waktu habis'),
                  const SizedBox(height: 24),
                ],
                if (a.requiredPhrase != null) ...[
                  Text(
                    'Ketik persis:\n"${a.requiredPhrase}"',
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
                    onPressed: _canDismiss ? _finishAndClose : null,
                    child:
                        Text(_remainingSeconds > 0 ? 'Terkunci...' : 'Selesai'),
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
  }
}
