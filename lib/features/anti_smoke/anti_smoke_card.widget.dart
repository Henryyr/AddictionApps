import 'package:addictionapps/core/helper/snackbar.helper.dart';
import 'package:addictionapps/core/helper/time_format.helper.dart';
import 'package:addictionapps/core/model/alert.enum.dart';
import 'package:addictionapps/core/model/alert.model.dart';
import 'package:addictionapps/core/widget/section_card.widget.dart';
import 'package:addictionapps/core/widget/status_badge.widget.dart';
import 'package:addictionapps/features/anti_smoke/anti_smoke.feature.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// UI card for configuring randomized Anti-Smoke reminders and sleep hours.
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
  late final AntiSmokeFeature _feature;
  final _minCtrl = TextEditingController(text: '45');
  final _maxCtrl = TextEditingController(text: '150');

  @override
  void initState() {
    super.initState();
    _feature = AntiSmokeFeature()..loadState();
  }

  Future<void> _pickSleepTime({required bool isStart}) async {
    HapticFeedback.lightImpact();
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? _feature.sleepStart : _feature.sleepEnd,
    );
    if (picked == null) return;
    final msg = await _feature.updateSleepTime(isStart: isStart, picked: picked);
    if (!mounted) return;
    showAppSnackBar(context, msg);
  }

  Future<void> _scheduleRandomReminder() async {
    HapticFeedback.mediumImpact();
    final msg = await _feature.scheduleRandomReminder(
      rawMin: _minCtrl.text,
      rawMax: _maxCtrl.text,
    );
    if (!mounted) return;
    showAppSnackBar(context, msg);
  }

  Future<void> _cancelRandomReminder() async {
    HapticFeedback.lightImpact();
    final msg = await _feature.cancelRandomReminder();
    if (!mounted) return;
    showAppSnackBar(context, msg);
  }

  @override
  void dispose() {
    _minCtrl.dispose();
    _maxCtrl.dispose();
    _feature.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _feature,
      builder: (context, _) {
        final isActive = _feature.isActive;
        return SectionCard(
          title: '3. Extreme Anti-Smoke',
          subtitle:
              'Muncul di jam random saat HP sedang dipakai (skip jika layar mati/tidur).',
          trailing: StatusBadge(
            label: isActive ? 'Aktif' : 'Nonaktif',
            isActive: isActive,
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
                      child:
                          Text('Mulai: ${formatTimeOfDay(_feature.sleepStart)}'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _pickSleepTime(isStart: false),
                      child:
                          Text('Selesai: ${formatTimeOfDay(_feature.sleepEnd)}'),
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
                      icon: Icon(isActive ? Icons.refresh : Icons.play_arrow),
                      label: Text(
                        isActive ? 'Perbarui Random' : 'Aktifkan Random',
                      ),
                    ),
                  ),
                  if (isActive) ...[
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
                      widget.onDebugTest(
                        AlertModel.byType(AlertType.antiSmoke),
                      );
                    },
                    icon: const Icon(Icons.bug_report),
                    label: const Text('Debug: Test Anti-Smoke Sekarang'),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
