import 'package:addictionapps/core/helper/snackbar.helper.dart';
import 'package:addictionapps/core/helper/time_format.helper.dart';
import 'package:addictionapps/core/model/alert.model.dart';
import 'package:addictionapps/core/model/lock_schedule.model.dart';
import 'package:addictionapps/core/widget/section_card.widget.dart';
import 'package:addictionapps/core/widget/status_badge.widget.dart';
import 'package:addictionapps/features/phone_lock/phone_lock.feature.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// UI card for creating and removing daily phone lock schedules.
class PhoneLockCard extends StatefulWidget {
  final List<LockSchedule> schedules;
  final void Function(TimeOfDay time, int durationMinutes) onAddSchedule;
  final ValueChanged<LockSchedule> onRemoveSchedule;
  final ValueChanged<AlertModel> onDebugTest;

  const PhoneLockCard({
    super.key,
    required this.schedules,
    required this.onAddSchedule,
    required this.onRemoveSchedule,
    required this.onDebugTest,
  });

  @override
  State<PhoneLockCard> createState() => _PhoneLockCardState();
}

class _PhoneLockCardState extends State<PhoneLockCard> {
  final _feature = PhoneLockFeature();
  final _durationCtrl = TextEditingController(text: '10');

  Future<void> _pickTime() async {
    HapticFeedback.lightImpact();
    final picked = await showTimePicker(
      context: context,
      initialTime: _feature.selectedTime,
    );
    if (picked != null) {
      _feature.setSelectedTime(picked);
    }
  }

  void _submit() {
    HapticFeedback.mediumImpact();
    final duration = _feature.parseValidDuration(_durationCtrl.text);
    if (duration == null) {
      showAppSnackBar(context, 'Durasi lock harus lebih dari 0 menit.');
      return;
    }
    widget.onAddSchedule(_feature.selectedTime, duration);
  }

  Future<void> _runDebugTest() async {
    HapticFeedback.lightImpact();
    final alert = await _feature.triggerDebugLock(_durationCtrl.text);
    if (!mounted) return;
    widget.onDebugTest(alert);
  }

  @override
  void dispose() {
    _durationCtrl.dispose();
    _feature.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.schedules.length;
    return ListenableBuilder(
      listenable: _feature,
      builder: (context, _) {
        return SectionCard(
          title: '2. Jadwal Kunci Harian',
          subtitle: 'Pilih jam mulai dan durasi kunci HP setiap hari.',
          trailing: StatusBadge(
            label: count > 0 ? '$count Jadwal' : 'Kosong',
            isActive: count > 0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: _pickTime,
                    icon: const Icon(Icons.access_time),
                    label: Text(formatTimeOfDay(_feature.selectedTime)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _durationCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Lock (Menit)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    icon: const Icon(Icons.add),
                    onPressed: _submit,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (widget.schedules.isEmpty)
                Text(
                  'Belum ada jadwal kunci harian.',
                  style: Theme.of(context).textTheme.bodySmall,
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: widget.schedules
                      .map(
                        (s) => InputChip(
                          label: Text(
                            'Tiap ${s.formattedTime} (${s.durationMinutes}m)',
                          ),
                          onDeleted: () {
                            HapticFeedback.lightImpact();
                            widget.onRemoveSchedule(s);
                          },
                        ),
                      )
                      .toList(),
                ),
              if (kDebugMode) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _runDebugTest,
                    icon: const Icon(Icons.bug_report),
                    label: const Text('Debug: Test Kunci HP Sekarang'),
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
