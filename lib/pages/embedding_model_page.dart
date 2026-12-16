import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../services/embedding_model_store.dart';

/// 「我的」→ 图片处理模型：查看状态、下载/暂停/删除加强版语义模型。
class EmbeddingModelPage extends StatefulWidget {
  const EmbeddingModelPage({super.key, this.store, this.startOnOpen = false});
  final bool startOnOpen;
  final EmbeddingModelStore? store;
  @override
  State<EmbeddingModelPage> createState() => _EmbeddingModelPageState();
}

class _EmbeddingModelPageState extends State<EmbeddingModelPage> {
  EmbeddingModelStore? _store;
  EmbeddingModelProgress? _progress;
  String? _error;
  bool _loading = true;
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    _load().then((_) {
      if (mounted &&
          widget.startOnOpen &&
          _store != null &&
          _store!.status != EmbeddingModelStatus.ready) {
        _download();
      }
    });
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final s = widget.store ?? await EmbeddingModelStore.open();
      if (mounted) setState(() => _store = s);
    } catch (_) {
      if (mounted) setState(() => _error = 'access');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _download() async {
    final s = _store;
    if (s == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await s.startDownload(onProgress: (p) {
        if (mounted) setState(() => _progress = p);
      });
      if (mounted &&
          widget.startOnOpen &&
          s.status == EmbeddingModelStatus.ready &&
          ModalRoute.of(context)?.isCurrent == true) {
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'download');
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _progress = null;
        });
      }
    }
  }

  Future<void> _pause() async {
    await _store?.pauseDownload();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _delete() async {
    final s = _store;
    final l = AppLocalizations.of(context);
    if (s == null || _busy) return;
    final ok = await showAdaptiveDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog.adaptive(
                    title: Text(l.modelDelete),
                    content: Text(l.modelDeleteConfirm),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: Text(l.dialogCancel)),
                      FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: Text(l.modelDelete))
                    ])) ??
        false;
    if (!ok || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await s.delete();
    } catch (_) {
      if (mounted) setState(() => _error = 'delete');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    if (_busy) {
      _store?.pauseDownload();
    }
    super.dispose();
  }

  String _mb(int b) => (b / 1000000).round().toString();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = _store;
    final status = s?.status ?? EmbeddingModelStatus.notInstalled;
    final downloading = _busy && s?.status == EmbeddingModelStatus.downloading;
    return Scaffold(
      appBar: AppBar(title: Text(l.modelTitle)),
      body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            Text(l.modelDesc, style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: 6),
            Text(l.modelSizeApprox,
                style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 16),
            Card(
                child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_loading)
                            Row(key: const Key('model-loading'), children: [
                              const SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2)),
                              const SizedBox(width: 12),
                              Expanded(child: Text(l.modelLoading)),
                            ])
                          else if (_error != 'access')
                            Row(children: [
                              Icon(switch (status) {
                                EmbeddingModelStatus.ready =>
                                  Icons.check_circle,
                                EmbeddingModelStatus.corrupt =>
                                  Icons.error_outline,
                                EmbeddingModelStatus.downloading =>
                                  Icons.downloading,
                                _ => Icons.cloud_download_outlined,
                              }),
                              const SizedBox(width: 12),
                              Expanded(
                                  child: Text(
                                      switch (status) {
                                        EmbeddingModelStatus.ready =>
                                          l.modelInstalledAt(
                                              _mb(s!.installedBytes)),
                                        EmbeddingModelStatus.corrupt =>
                                          l.modelStatusCorrupt,
                                        EmbeddingModelStatus.downloading =>
                                          l.modelStatusDownloading,
                                        EmbeddingModelStatus.partial =>
                                          l.modelStatusPartial,
                                        _ => l.modelStatusMissing,
                                      },
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium)),
                            ]),
                          if (_progress != null) ...[
                            const SizedBox(height: 12),
                            LinearProgressIndicator(
                                value: _progress!.totalBytes == 0
                                    ? null
                                    : _progress!.receivedBytes /
                                        _progress!.totalBytes),
                            const SizedBox(height: 6),
                            Text(l.modelProgress(_mb(_progress!.receivedBytes),
                                _mb(_progress!.totalBytes))),
                          ],
                          if (_error != null) ...[
                            const SizedBox(height: 8),
                            Semantics(
                                liveRegion: true,
                                child: Text(
                                    switch (_error) {
                                      'access' => l.modelAccessFailed,
                                      'delete' => l.modelDeleteFailed,
                                      _ => l.modelDownloadFailed,
                                    },
                                    key: _error == 'access'
                                        ? const Key('model-access-error')
                                        : null,
                                    style: TextStyle(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .error))),
                          ],
                        ]))),
            const SizedBox(height: 12),
            Text(l.modelWifiHint,
                style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 8),
            Wrap(spacing: 12, children: [
              if (_error == 'access')
                OutlinedButton.icon(
                    key: const Key('model-retry'),
                    onPressed: _loading ? null : _load,
                    icon: const Icon(Icons.refresh),
                    label: Text(l.modelRetry))
              else if (_loading || s == null)
                const SizedBox.shrink()
              else if (status == EmbeddingModelStatus.ready)
                OutlinedButton.icon(
                    onPressed: _busy ? null : _delete,
                    icon: const Icon(Icons.delete_outline),
                    label: Text(l.modelDelete))
              else if (downloading)
                FilledButton.icon(
                    onPressed: _pause,
                    icon: const Icon(Icons.pause),
                    label: Text(l.modelPause))
              else
                FilledButton.icon(
                    key: const Key('model-download'),
                    onPressed: _busy ? null : _download,
                    icon: const Icon(Icons.download),
                    label: Text(status == EmbeddingModelStatus.partial
                        ? l.modelResume
                        : l.modelDownload)),
            ]),
          ]),
    );
  }
}
