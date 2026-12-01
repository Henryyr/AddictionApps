import 'package:addictionapps/core/model/alert.enum.dart';
import 'package:addictionapps/core/model/alert.model.dart';
import 'package:addictionapps/core/service/bridge.service.dart';
import 'package:addictionapps/core/widget/section_card.widget.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class UrlBlockerCard extends StatefulWidget {
  final List<String> blockedUrls;
  final ValueChanged<String> onAddUrl;
  final ValueChanged<String> onRemoveUrl;
  final void Function(String oldUrl, String newUrl) onEditUrl;
  final ValueChanged<AlertModel> onDebugTest;

  const UrlBlockerCard({
    super.key,
    required this.blockedUrls,
    required this.onAddUrl,
    required this.onRemoveUrl,
    required this.onEditUrl,
    required this.onDebugTest,
  });

  @override
  State<UrlBlockerCard> createState() => _UrlBlockerCardState();
}

class _UrlBlockerCardState extends State<UrlBlockerCard>
    with WidgetsBindingObserver {
  final _urlCtrl = TextEditingController();
  bool _isListUnlocked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && _isListUnlocked) {
      setState(() => _isListUnlocked = false);
    }
  }

  void _showMsg(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(behavior: SnackBarBehavior.floating, content: Text(text)),
      );
  }

  void _submit() {
    HapticFeedback.lightImpact();
    final url = _urlCtrl.text.trim().toLowerCase();
    if (url.isEmpty) {
      _showMsg('Masukkan URL atau kata kunci dulu.');
      return;
    }
    if (widget.blockedUrls.contains(url)) {
      _showMsg('"$url" sudah ada di daftar blokir.');
      return;
    }
    widget.onAddUrl(url);
    _urlCtrl.clear();
    _showMsg('"$url" ditambahkan ke daftar blokir.');
  }

  Future<void> _unlockList() async {
    HapticFeedback.lightImpact();
    final ok = await Bridge.authenticateDevice();
    if (!mounted) return;
    if (ok) {
      setState(() => _isListUnlocked = true);
    } else {
      _showMsg('Verifikasi sandi HP dibatalkan atau gagal.');
    }
  }

  Future<void> _promptEditUrl(String oldUrl) async {
    final editCtrl = TextEditingController(text: oldUrl);
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit URL Terblokir'),
        content: TextField(
          controller: editCtrl,
          autofocus: true,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            hintText: 'contoh: twitter.com',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, editCtrl.text.trim().toLowerCase()),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    editCtrl.dispose();
    if (updated == null || updated.isEmpty || updated == oldUrl) return;
    if (widget.blockedUrls.contains(updated)) {
      _showMsg('"$updated" sudah ada di daftar.');
      return;
    }
    widget.onEditUrl(oldUrl, updated);
    _showMsg('Diubah menjadi "$updated".');
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _urlCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.blockedUrls.length;
    return SectionCard(
      title: '1. Dynamic URL Blocker',
      subtitle: 'Browser akan otomatis keluar jika membuka URL/kata kunci ini.',
      trailing: StatusBadge(
        label: count > 0 ? '$count URL' : 'Kosong',
        isActive: count > 0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _urlCtrl,
                  onSubmitted: (_) => _submit(),
                  decoration: const InputDecoration(
                    hintText: 'contoh: twitter.com',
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
          if (count == 0)
            Text(
              'Belum ada URL diblokir.',
              style: Theme.of(context).textTheme.bodySmall,
            )
          else if (!_isListUnlocked)
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _unlockList,
                icon: const Icon(Icons.lock),
                label: Text('Lihat / Edit / Hapus Daftar ($count URL) • Sandi HP'),
              ),
            )
          else ...[
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: widget.blockedUrls
                  .map(
                    (url) => InputChip(
                      label: Text(url),
                      onPressed: () => _promptEditUrl(url),
                      onDeleted: () {
                        HapticFeedback.lightImpact();
                        widget.onRemoveUrl(url);
                        _showMsg('"$url" dihapus.');
                      },
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => setState(() => _isListUnlocked = false),
                icon: const Icon(Icons.visibility_off, size: 16),
                label: const Text('Sembunyikan Daftar'),
              ),
            ),
          ],
          if (kDebugMode) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  widget.onDebugTest(AlertModel.byType(AlertType.urlBlock));
                },
                icon: const Icon(Icons.bug_report),
                label: const Text('Debug: Test URL Blocker'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
