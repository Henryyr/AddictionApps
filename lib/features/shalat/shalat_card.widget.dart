import 'package:addictionapps/core/model/alert.enum.dart';
import 'package:addictionapps/core/model/alert.model.dart';
import 'package:addictionapps/core/service/bridge.service.dart';
import 'package:addictionapps/core/widget/section_card.widget.dart';
import 'package:adhan/adhan.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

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
  final _lockCtrl = TextEditingController(text: '10');
  bool _isActive = false;

  @override
  void initState() {
    super.initState();
    _loadState();
  }

  Future<void> _loadState() async {
    final active = await Bridge.isShalatActive();
    if (!mounted) return;
    setState(() => _isActive = active);
  }

  String _fmtDateTime(DateTime dt) =>
      '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

  String _nextPrayerName(PrayerTimes? times) {
    if (times == null) return 'DZUHUR';
    final next = times.nextPrayer();
    switch (next) {
      case Prayer.fajr:
        return 'SUBUH';
      case Prayer.dhuhr:
        return 'DZUHUR';
      case Prayer.asr:
        return 'ASHAR';
      case Prayer.maghrib:
        return 'MAGHRIB';
      case Prayer.isha:
        return 'ISYA';
      default:
        return 'SUBUH';
    }
  }

  Future<void> _schedule5Waktu() async {
    HapticFeedback.mediumImpact();
    final times = widget.prayerTimes;
    if (times == null) return;

    final lockMinutes = int.tryParse(_lockCtrl.text) ?? 10;
    final baseAlert = AlertModel.byType(AlertType.shalatNow).copyWith(
      lockDurationMinutes: lockMinutes,
    );

    final prayers = [
      (code: 101, name: 'SUBUH', time: times.fajr),
      (code: 102, name: 'DZUHUR', time: times.dhuhr),
      (code: 103, name: 'ASHAR', time: times.asr),
      (code: 104, name: 'MAGHRIB', time: times.maghrib),
      (code: 105, name: 'ISYA', time: times.isha),
    ];

    try {
      final now = DateTime.now();
      for (final p in prayers) {
        final trigger = p.time.isAfter(now)
            ? p.time
            : p.time.add(const Duration(days: 1));
        await Bridge.scheduleAlert(
          requestCode: p.code,
          triggerAt: trigger,
          alert: baseAlert.copyWith(title: 'WAKTUNYA SHALAT ${p.name}'),
          repeatDaily: true,
        );
      }
      await Bridge.setShalatActive(true);

      if (!mounted) return;
      setState(() => _isActive = true);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(
              'Jadwal shalat 5 waktu AKTIF (kunci HP $lockMinutes menit).',
            ),
          ),
        );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text('Gagal mengaktifkan jadwal shalat: $e'),
          ),
        );
    }
  }

  @override
  void dispose() {
    _lockCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final times = widget.prayerTimes;
    final subtitle = times == null
        ? null
        : 'Subuh: ${_fmtDateTime(times.fajr)} | '
            'Dzuhur: ${_fmtDateTime(times.dhuhr)} | '
            'Ashar: ${_fmtDateTime(times.asr)} | '
            'Maghrib: ${_fmtDateTime(times.maghrib)} | '
            'Isya: ${_fmtDateTime(times.isha)}';

    return SectionCard(
      title: '4. Extreme Shalat + Lock HP',
      subtitle: subtitle,
      trailing: StatusBadge(
        label: _isActive ? 'Aktif' : 'Nonaktif',
        isActive: _isActive,
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _lockCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Kunci HP (Menit)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.green.shade700,
                ),
                onPressed: _schedule5Waktu,
                icon: Icon(_isActive ? Icons.check : Icons.notifications_active),
                label: Text(_isActive ? 'Perbarui 5 Waktu' : 'Aktifkan 5 Waktu'),
              ),
            ],
          ),
          if (kDebugMode) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  HapticFeedback.lightImpact();
                  final mins = int.tryParse(_lockCtrl.text) ?? 10;
                  await Bridge.lockPhoneNow(mins);
                  if (!mounted) return;
                  widget.onDebugTest(
                    AlertModel.byType(AlertType.shalatNow).copyWith(
                      title: 'WAKTUNYA SHALAT ${_nextPrayerName(times)}',
                      lockDurationMinutes: mins,
                    ),
                  );
                },
                icon: const Icon(Icons.bug_report),
                label: const Text('Debug: Test Shalat Sekarang'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
