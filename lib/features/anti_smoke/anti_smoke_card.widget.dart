import 'dart:math';
import 'package:addictionapps/core/model/alert.enum.dart';
import 'package:addictionapps/core/model/alert.model.dart';
import 'package:addictionapps/core/service/bridge.service.dart';
import 'package:addictionapps/core/widget/section_card.widget.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class AntiSmokeCard extends StatefulWidget {
  final ValueChanged<AlertModel> onDebugTest;

  const AntiSmokeCard({
    super.key,
    required this.onDebugTest,
  });

  @override
  State<AntiSmokeCard> createState() => _AntiSmokeCardState();
}

class _AntiSmokeCardState extends State<AntiSmokeCard> {
  final _minCtrl = TextEditingController(text: '45');
  final _maxCtrl = TextEditingController(text: '150');

  TimeOfDay _sleepStart = const TimeOfDay(hour: 22, minute: 0);
  TimeOfDay _sleepEnd = const TimeOfDay(hour: 5, minute: 0);
  bool _isActive = false;

  @override
  void initState() {
    super.initState();
    _loadState();
  }

  Future<void> _loadState() async {
    final sleep = await Bridge.getSleepHours();
    final active = await Bridge.isAntiSmokeActive();
    if (!mounted) return;
    setState(() {
      _sleepStart = TimeOfDay(
        hour: sleep.startMin ~/ 60,
        minute: sleep.startMin % 60,
      );
      _sleepEnd = TimeOfDay(
        hour: sleep.endMin ~/ 60,
        minute: sleep.endMin % 60,
      );
      _isActive = active;
    });
  }

  String _fmt(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  void _showMsg(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(behavior: SnackBarBehavior.floating, content: Text(text)),
      );
  }

  Future<void> _pickSleepTime({required bool isStart}) async {
    HapticFeedback.lightImpact();
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? _sleepStart : _sleepEnd,
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _sleepStart = picked;
      } else {
        _sleepEnd = picked;
      }
    });
    await Bridge.setSleepHours(
      startHour: _sleepStart.hour,
      startMinute: _sleepStart.minute,
      endHour: _sleepEnd.hour,
      endMinute: _sleepEnd.minute,
    );
    _showMsg('Jam tidur disimpan: ${_fmt(_sleepStart)} - ${_fmt(_sleepEnd)}');
  }

  Future<void> _scheduleRandomReminder() async {
    HapticFeedback.mediumImpact();
    final minMins = max(1, int.tryParse(_minCtrl.text) ?? 45);
    final maxMins = max(minMins, int.tryParse(_maxCtrl.text) ?? 150);
    final firstDelay = minMins == maxMins
        ? minMins
        : minMins + Random().nextInt(maxMins - minMins + 1);

    try {
      await Bridge.setSleepHours(
        startHour: _sleepStart.hour,
        startMinute: _sleepStart.minute,
        endHour: _sleepEnd.hour,
        endMinute: _sleepEnd.minute,
      );

      await Bridge.scheduleAlert(
        requestCode: 201,
        triggerAt: DateTime.now().add(Duration(minutes: firstDelay)),
        alert: AlertModel.byType(AlertType.antiSmoke),
        onlyWhenScreenOn: true,
        respectSleepHours: true,
        randomMinMinutes: minMins,
        randomMaxMinutes: maxMins,
      );
      await Bridge.setAntiSmokeActive(true);

      if (!mounted) return;
      setState(() => _isActive = true);
      _showMsg(
        'Anti-Smoke random AKTIF ($minMins–$maxMins m, alarm pertama ~$firstDelay m lagi).',
      );
    } catch (e) {
      if (!mounted) return;
      _showMsg('Gagal menjadwalkan Anti-Smoke: $e');
    }
  }

  Future<void> _cancelRandomReminder() async {
    HapticFeedback.lightImpact();
    await Bridge.cancelAlert(201);
    await Bridge.setAntiSmokeActive(false);
    if (!mounted) return;
    setState(() => _isActive = false);
    _showMsg('Pengingat Anti-Smoke dimatikan.');
  }

  @override
  void dispose() {
    _minCtrl.dispose();
    _maxCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: '3. Extreme Anti-Smoke',
      subtitle:
          'Muncul di jam random saat HP sedang dipakai (skip jika layar mati/tidur).',
      trailing: StatusBadge(
        label: _isActive ? 'Aktif' : 'Nonaktif',
        isActive: _isActive,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _minCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Min (Menit)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _maxCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Max (Menit)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Jam Tidur (Tidak Akan Mengganggu):',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _pickSleepTime(isStart: true),
                  child: Text('Mulai: ${_fmt(_sleepStart)}'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _pickSleepTime(isStart: false),
                  child: Text('Selesai: ${_fmt(_sleepEnd)}'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.red.shade700,
                  ),
                  onPressed: _scheduleRandomReminder,
                  icon: Icon(_isActive ? Icons.refresh : Icons.play_arrow),
                  label: Text(_isActive ? 'Perbarui Random' : 'Aktifkan Random'),
                ),
              ),
              if (_isActive) ...[
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: _cancelRandomReminder,
                  child: const Text('Matikan'),
                ),
              ],
            ],
          ),
          if (kDebugMode) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  widget.onDebugTest(AlertModel.byType(AlertType.antiSmoke));
                },
                icon: const Icon(Icons.bug_report),
                label: const Text('Debug: Test Anti-Smoke Sekarang'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
