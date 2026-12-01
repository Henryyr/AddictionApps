import 'package:addictionapps/core/model/alert.model.dart';
import 'package:addictionapps/core/model/lock_schedule.model.dart';
import 'package:addictionapps/core/service/bridge.service.dart';
import 'package:addictionapps/core/widget/overlay.widget.dart';
import 'package:addictionapps/features/anti_smoke/anti_smoke_card.widget.dart';
import 'package:addictionapps/features/dashboard/permission_banner.widget.dart';
import 'package:addictionapps/features/phone_lock/phone_lock_card.widget.dart';
import 'package:addictionapps/features/shalat/shalat_card.widget.dart';
import 'package:addictionapps/features/url_blocker/url_blocker_card.widget.dart';
import 'package:adhan/adhan.dart';
import 'package:material_ui/material_ui.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  List<String> _blockedUrls = [];
  List<LockSchedule> _lockSchedules = [];
  PrayerTimes? _prayerTimes;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    final urls = await Bridge.getBlockedUrls();
    final schedules = await Bridge.getLockSchedules();
    final coords = Coordinates(-8.6500, 115.2167);
    final params = CalculationMethod.singapore.getParameters()
      ..madhab = Madhab.shafi;

    if (!mounted) return;
    setState(() {
      _blockedUrls = urls;
      _lockSchedules = schedules;
      _prayerTimes = PrayerTimes.today(coords, params);
    });
  }

  Future<void> _addUrl(String url) async {
    setState(() => _blockedUrls.add(url));
    await Bridge.saveBlockedUrls(_blockedUrls);
  }

  Future<void> _removeUrl(String url) async {
    setState(() => _blockedUrls.remove(url));
    await Bridge.saveBlockedUrls(_blockedUrls);
  }

  Future<void> _editUrl(String oldUrl, String newUrl) async {
    final idx = _blockedUrls.indexOf(oldUrl);
    if (idx == -1 || _blockedUrls.contains(newUrl)) return;
    setState(() => _blockedUrls[idx] = newUrl);
    await Bridge.saveBlockedUrls(_blockedUrls);
  }

  Future<void> _addSchedule(TimeOfDay time, int durationMinutes) async {
    final updated = await Bridge.addLockSchedule(
      hour: time.hour,
      minute: time.minute,
      durationMinutes: durationMinutes,
    );
    if (!mounted) return;
    setState(() => _lockSchedules = updated);

    final hh = time.hour.toString().padLeft(2, '0');
    final mm = time.minute.toString().padLeft(2, '0');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Jadwal ditambah: tiap $hh:$mm ($durationMinutes menit)'),
      ),
    );
  }

  Future<void> _removeSchedule(LockSchedule item) async {
    final updated = await Bridge.removeLockSchedule(item.id);
    if (!mounted) return;
    setState(() => _lockSchedules = updated);
  }

  void _openDebugOverlay(AlertModel alert) {
    if (ExtremeOverlayScreen.isOpen) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ExtremeOverlayScreen(alert: alert)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Addiction Control')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const PermissionBanner(),
          const SizedBox(height: 16),
          UrlBlockerCard(
            blockedUrls: _blockedUrls,
            onAddUrl: _addUrl,
            onRemoveUrl: _removeUrl,
            onEditUrl: _editUrl,
            onDebugTest: _openDebugOverlay,
          ),
          PhoneLockCard(
            schedules: _lockSchedules,
            onAddSchedule: _addSchedule,
            onRemoveSchedule: _removeSchedule,
            onDebugTest: _openDebugOverlay,
          ),
          AntiSmokeCard(onDebugTest: _openDebugOverlay),
          ShalatCard(
            prayerTimes: _prayerTimes,
            onDebugTest: _openDebugOverlay,
          ),
        ],
      ),
    );
  }
}
