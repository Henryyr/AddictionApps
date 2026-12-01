import 'package:addictionapps/core/model/alert.enum.dart';
import 'package:addictionapps/core/model/alert.model.dart';
import 'package:addictionapps/core/model/lock_schedule.model.dart';
import 'package:addictionapps/core/service/bridge.service.dart';
import 'package:addictionapps/core/widget/section_card.widget.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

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
  final _durationCtrl = TextEditingController(text: '10');
  TimeOfDay _selectedTime = const TimeOfDay(hour: 8, minute: 0);

  String _fmtTimeOfDay(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _pickTime() async {
    HapticFeedback.lightImpact();
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );
    if (picked != null) {
      setState(() => _selectedTime = picked);
    }
  }

  void _submit() {
    HapticFeedback.mediumImpact();
    final duration = int.tryParse(_durationCtrl.text) ?? 0;
    if (duration <= 0) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text('Durasi lock harus lebih dari 0 menit.'),
          ),
        );
      return;
    }
    widget.onAddSchedule(_selectedTime, duration);
  }

  @override
  void dispose() {
    _durationCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.schedules.length;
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
                label: Text(_fmtTimeOfDay(_selectedTime)),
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
                      label:
                          Text('Tiap ${s.formattedTime} (${s.durationMinutes}m)'),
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
                onPressed: () async {
                  HapticFeedback.lightImpact();
                  final mins = int.tryParse(_durationCtrl.text) ?? 10;
                  await Bridge.lockPhoneNow(mins);
                  if (!mounted) return;
                  widget.onDebugTest(
                    AlertModel.byType(AlertType.phoneLock)
                        .copyWith(lockDurationMinutes: mins),
                  );
                },
                icon: const Icon(Icons.bug_report),
                label: const Text('Debug: Test Kunci HP Sekarang'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
