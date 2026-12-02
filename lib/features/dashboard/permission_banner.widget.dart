import 'package:addictionapps/features/dashboard/permission_banner.feature.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Displays required Android permissions, battery status, and local DNS VPN toggle.
class PermissionBanner extends StatefulWidget {
  const PermissionBanner({super.key});

  @override
  State<PermissionBanner> createState() => _PermissionBannerState();
}

class _PermissionBannerState extends State<PermissionBanner>
    with WidgetsBindingObserver {
  late final PermissionBannerFeature _feature;
  bool _dialogOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _feature = PermissionBannerFeature();
    _refreshAndPromptIfNeeded();
  }

  Future<void> _refreshAndPromptIfNeeded() async {
    final shouldPrompt = await _feature.refreshStatus();
    if (!mounted || !shouldPrompt || _dialogOpen) return;
    _showSetupDialog();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _feature.refreshStatus();
    }
  }

  void _showSetupDialog() {
    _dialogOpen = true;
    showDialog<void>(
      context: context,
      builder: (ctx) => ListenableBuilder(
        listenable: _feature,
        builder: (ctx, _) {
          return AlertDialog(
            title: const Text('Aktifkan Izin Penting'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Agar lock & jadwal berjalan penuh di Samsung/Android:',
                    style: TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  if (!_feature.usageStatsOn || !_feature.overlayOn) ...[
                    OutlinedButton.icon(
                      onPressed: _feature.openAppDetailsSettings,
                      icon: const Icon(Icons.app_settings_alt),
                      label: const Text(
                        'Buka Info Aplikasi (⋮ → Izinkan Setelan Terbatas)',
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (!_feature.usageStatsOn) ...[
                    FilledButton.tonalIcon(
                      onPressed: _feature.openUsageStatsSettings,
                      icon: const Icon(Icons.query_stats),
                      label: const Text('Aktifkan Usage Access'),
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (!_feature.overlayOn) ...[
                    FilledButton.tonalIcon(
                      onPressed: _feature.openOverlaySettings,
                      icon: const Icon(Icons.layers),
                      label: const Text('Aktifkan Tampil di Atas Aplikasi'),
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (!_feature.batteryUnrestricted) ...[
                    FilledButton.tonalIcon(
                      onPressed: _feature.openBatteryOptimizationSettings,
                      icon: const Icon(Icons.battery_charging_full),
                      label: const Text('Izinkan Baterai Tidak Dibatasi'),
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (!_feature.exactAlarmOn) ...[
                    FilledButton.tonalIcon(
                      onPressed: _feature.openExactAlarmSettings,
                      icon: const Icon(Icons.alarm),
                      label: const Text('Aktifkan Izin Alarm Akurat'),
                    ),
                  ],
                  if (!_feature.hasMissingCriticalPermissions)
                    const Text(
                      'Semua izin utama sudah aktif!',
                      style: TextStyle(
                        color: Colors.green,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Tutup'),
              ),
            ],
          );
        },
      ),
    ).whenComplete(() => _dialogOpen = false);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _feature.dispose();
    super.dispose();
  }

  Widget _buildButton({
    required String label,
    required bool granted,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    final color = granted ? Colors.green : Colors.orange;
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        side: BorderSide(color: color.withValues(alpha: 0.7)),
        backgroundColor: color.withValues(alpha: 0.1),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
      onPressed: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Icon(
            granted ? Icons.check_circle : Icons.warning_amber_rounded,
            size: 18,
            color: color,
          ),
          const SizedBox(width: 4),
          Text(
            granted ? 'Aktif' : 'Belum Aktif',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _feature,
      builder: (context, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildButton(
              label: 'Akses Penggunaan Aplikasi (Usage Access)',
              granted: _feature.usageStatsOn,
              icon: Icons.query_stats,
              onTap: _feature.openUsageStatsSettings,
            ),
            const SizedBox(height: 8),
            _buildButton(
              label: 'Tampil di Atas Aplikasi Lain',
              granted: _feature.overlayOn,
              icon: Icons.layers,
              onTap: _feature.openOverlaySettings,
            ),
            const SizedBox(height: 8),
            _buildButton(
              label: 'Baterai Tidak Dibatasi (Background)',
              granted: _feature.batteryUnrestricted,
              icon: Icons.battery_charging_full,
              onTap: _feature.openBatteryOptimizationSettings,
            ),
            const SizedBox(height: 8),
            _buildButton(
              label: 'VPN Lokal Pemblokir Domain',
              granted: _feature.vpnActive,
              icon: Icons.vpn_lock,
              onTap: _feature.toggleUrlVpn,
            ),
            const SizedBox(height: 8),
            _buildButton(
              label: 'Izin Alarm Akurat',
              granted: _feature.exactAlarmOn,
              icon: Icons.alarm,
              onTap: _feature.openExactAlarmSettings,
            ),
            if (!_feature.usageStatsOn || !_feature.overlayOn) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: _feature.openAppDetailsSettings,
                icon: const Icon(Icons.app_settings_alt, size: 18),
                label: const Text(
                  'Izin terkunci? Buka Info Aplikasi (⋮ → Setelan Terbatas)',
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
