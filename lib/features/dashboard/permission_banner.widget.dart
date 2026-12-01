import 'package:addictionapps/core/service/bridge.service.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class PermissionBanner extends StatefulWidget {
  const PermissionBanner({super.key});

  @override
  State<PermissionBanner> createState() => _PermissionBannerState();
}

class _PermissionBannerState extends State<PermissionBanner>
    with WidgetsBindingObserver {
  bool _accessibilityOn = false;
  bool _overlayOn = false;
  bool _exactAlarmOn = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshStatus();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshStatus();
    }
  }

  Future<void> _refreshStatus() async {
    final status = await Bridge.getPermissionStatus();
    if (!mounted) return;
    setState(() {
      _accessibilityOn = status.accessibility;
      _overlayOn = status.overlay;
      _exactAlarmOn = status.exactAlarm;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildButton(
          label: 'Accessibility Service',
          granted: _accessibilityOn,
          icon: Icons.security,
          onTap: Bridge.openAccessibilitySettings,
        ),
        const SizedBox(height: 8),
        _buildButton(
          label: 'Tampil di Atas Aplikasi Lain',
          granted: _overlayOn,
          icon: Icons.layers,
          onTap: Bridge.openOverlaySettings,
        ),
        const SizedBox(height: 8),
        _buildButton(
          label: 'Izin Alarm Akurat',
          granted: _exactAlarmOn,
          icon: Icons.alarm,
          onTap: Bridge.openExactAlarmSettings,
        ),
      ],
    );
  }
}
