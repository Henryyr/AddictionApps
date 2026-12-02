import 'package:addictionapps/core/helper/snackbar.helper.dart';
import 'package:addictionapps/core/helper/time_format.helper.dart';
import 'package:addictionapps/core/model/alert.model.dart';
import 'package:addictionapps/core/service/bridge.service.dart';
import 'package:addictionapps/features/anti_smoke/anti_smoke_card.widget.dart';
import 'package:addictionapps/features/dashboard/dashboard.feature.dart';
import 'package:addictionapps/features/dashboard/permission_banner.widget.dart';
import 'package:addictionapps/features/overlay/extreme_overlay.screen.dart';
import 'package:addictionapps/features/phone_lock/phone_lock_card.widget.dart';
import 'package:addictionapps/features/shalat/shalat_card.widget.dart';
import 'package:addictionapps/features/url_blocker/url_blocker_card.widget.dart';
import 'package:material_ui/material_ui.dart';

/// Main dashboard screen displaying permissions and all control modules.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late final DashboardFeature _feature;

  @override
  void initState() {
    super.initState();
    _feature = DashboardFeature()..loadInitialData();
  }

  @override
  void dispose() {
    _feature.dispose();
    super.dispose();
  }

  Future<void> _handleAddSchedule(TimeOfDay time, int durationMinutes) async {
    await _feature.addSchedule(time, durationMinutes);
    if (!mounted) return;
    showAppSnackBar(
      context,
      'Jadwal ditambah: tiap ${formatTimeOfDay(time)} ($durationMinutes menit)',
    );
  }

  Future<void> _openDebugOverlay(AlertModel alert) async {
    final shownNative = await Bridge.showSystemOverlay(alert);
    if (shownNative || !mounted || ExtremeOverlayScreen.isOpen) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ExtremeOverlayScreen(alert: alert)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Addiction Control')),
      body: ListenableBuilder(
        listenable: _feature,
        builder: (context, _) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const PermissionBanner(),
              const SizedBox(height: 16),
              UrlBlockerCard(
                blockedUrls: _feature.blockedUrls,
                onAddUrl: _feature.addUrl,
                onRemoveUrl: _feature.removeUrl,
                onEditUrl: _feature.editUrl,
                onDebugTest: _openDebugOverlay,
              ),
              PhoneLockCard(
                schedules: _feature.lockSchedules,
                onAddSchedule: _handleAddSchedule,
                onRemoveSchedule: _feature.removeSchedule,
                onDebugTest: _openDebugOverlay,
              ),
              AntiSmokeCard(onDebugTest: _openDebugOverlay),
              ShalatCard(
                prayerTimes: _feature.prayerTimes,
                onDebugTest: _openDebugOverlay,
              ),
            ],
          );
        },
      ),
    );
  }
}
