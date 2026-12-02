import 'package:addictionapps/core/helper/snackbar.helper.dart';
import 'package:addictionapps/core/model/alert.model.dart';
import 'package:addictionapps/core/widget/section_card.widget.dart';
import 'package:addictionapps/core/widget/status_badge.widget.dart';
import 'package:addictionapps/features/shalat/shalat.feature.dart';
import 'package:adhan/adhan.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// UI card for activating 5-daily prayer reminders and phone lock duration.
class ShalatCard extends StatefulWidget {
  final PrayerTimes? prayerTimes;
  final ValueChanged<AlertModel> onDebugTest;

  const ShalatCard({
    super.key,
    required this.prayerTimes,
    required this.onDebugTest,
  });

  @override
  State<ShalatCard> createState() => _ShalatCardState();
}

class _ShalatCardState extends State<ShalatCard> {
  late final ShalatFeature _feature;
  final _lockCtrl = TextEditingController(text: '10');

  @override
  void initState() {
    super.initState();
    _feature = ShalatFeature()..loadState();
  }

  Future<void> _schedule5Waktu() async {
    HapticFeedback.mediumImpact();
    final msg = await _feature.schedule5Waktu(
      widget.prayerTimes,
      _lockCtrl.text,
    );
    if (!mounted || msg == null) return;
    showAppSnackBar(context, msg);
  }

  Future<void> _cancel5Waktu() async {
    HapticFeedback.lightImpact();
    final msg = await _feature.cancel5Waktu();
    if (!mounted) return;
    showAppSnackBar(context, msg);
  }

  Future<void> _runDebugTest() async {
    HapticFeedback.lightImpact();
    final alert = await _feature.triggerDebugShalat(
      widget.prayerTimes,
      _lockCtrl.text,
    );
    if (!mounted) return;
    widget.onDebugTest(alert);
  }

  @override
  void dispose() {
    _lockCtrl.dispose();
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
          title: '4. Extreme Shalat + Lock HP',
          subtitle: _feature.formatPrayerSummary(widget.prayerTimes),
          trailing: StatusBadge(
            label: isActive ? 'Aktif' : 'Nonaktif',
            isActive: isActive,
          ),
          child: Column(
            children: [
              TextField(
                controller: _lockCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Kunci HP (Menit)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.green.shade700,
                      ),
                      onPressed: _schedule5Waktu,
                      icon: Icon(
                        isActive ? Icons.check : Icons.notifications_active,
                      ),
                      label: Text(
                        isActive ? 'Perbarui 5 Waktu' : 'Aktifkan 5 Waktu',
                      ),
                    ),
                  ),
                  if (isActive) ...[
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: _cancel5Waktu,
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
                    onPressed: _runDebugTest,
                    icon: const Icon(Icons.bug_report),
                    label: const Text('Debug: Test Shalat Sekarang'),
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
