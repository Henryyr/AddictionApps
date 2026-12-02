import 'package:addictionapps/core/helper/snackbar.helper.dart';
import 'package:addictionapps/core/model/alert.enum.dart';
import 'package:addictionapps/core/model/alert.model.dart';
import 'package:addictionapps/core/widget/section_card.widget.dart';
import 'package:addictionapps/core/widget/status_badge.widget.dart';
import 'package:addictionapps/features/url_blocker/url_blocker.feature.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// UI card for managing blocked URLs/keywords.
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
  final _feature = UrlBlockerFeature();
  final _urlCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _feature.onLifecycleChanged(state);
  }

  void _submit() {
    HapticFeedback.lightImpact();
    final result = _feature.validateNewUrl(_urlCtrl.text, widget.blockedUrls);
    if (result.error != null) {
      showAppSnackBar(context, result.error!);
      return;
    }
    final url = result.url!;
    widget.onAddUrl(url);
    _urlCtrl.clear();
    showAppSnackBar(context, '"$url" ditambahkan ke daftar blokir.');
  }

  Future<void> _unlockList() async {
    HapticFeedback.lightImpact();
    final ok = await _feature.unlockList();
    if (!mounted || ok) return;
    showAppSnackBar(context, 'Verifikasi sandi HP dibatalkan atau gagal.');
  }

  Future<void> _promptEditUrl(String oldUrl) async {
    final editCtrl = TextEditingController(text: oldUrl);
    final rawUpdated = await showDialog<String>(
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
            onPressed: () => Navigator.pop(ctx, editCtrl.text),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    editCtrl.dispose();
    if (rawUpdated == null || !mounted) return;

    final result =
        _feature.validateEditedUrl(oldUrl, rawUpdated, widget.blockedUrls);
    if (result.error != null) {
      showAppSnackBar(context, result.error!);
      return;
    }
    if (result.url == null) return;
    widget.onEditUrl(oldUrl, result.url!);
    showAppSnackBar(context, 'Diubah menjadi "${result.url}".');
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _urlCtrl.dispose();
    _feature.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.blockedUrls.length;
    return ListenableBuilder(
      listenable: _feature,
      builder: (context, _) {
        return SectionCard(
          title: '1. Dynamic URL Blocker',
          subtitle:
              'Domain terblokir akan ditolak via VPN lokal (aman untuk aplikasi bank).',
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
              else if (!_feature.isListUnlocked)
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _unlockList,
                    icon: const Icon(Icons.lock),
                    label: Text(
                      'Lihat / Edit / Hapus Daftar ($count URL) • Sandi HP',
                    ),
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
                            showAppSnackBar(context, '"$url" dihapus.');
                          },
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: _feature.lockList,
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
      },
    );
  }
}
