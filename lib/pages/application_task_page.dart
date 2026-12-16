import '../widgets/delete_dialog.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../l10n/app_localizations.dart';
import '../l10n/l10n_helpers.dart';
import '../models/application_task.dart';
import '../models/photo_spec.dart';
import '../services/application_task_store.dart';
import '../services/application_delivery.dart';
import '../services/photo_file_inspection.dart';
import '../widgets/photo_input.dart';
import '../widgets/task_details_dialog.dart';
import 'photo_spec_picker_page.dart';
import 'photo_finder_page.dart';
import 'edit_page.dart';
import 'result_page.dart';
import 'requirements_import_page.dart';
import 'delivery_overview_page.dart';

class ApplicationTaskPage extends StatefulWidget {
  const ApplicationTaskPage(
      {super.key, required this.taskId, this.store, this.launchFinder = false});
  final String taskId;
  final bool launchFinder;
  final ApplicationTaskStore? store;
  @override
  State<ApplicationTaskPage> createState() => _ApplicationTaskPageState();
}

class _ApplicationTaskPageState extends State<ApplicationTaskPage> {
  ApplicationTaskStore? _store;
  ApplicationTask? _task;
  bool _busy = false, _error = false, _finderLaunched = false;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      _store ??= widget.store ?? await ApplicationTaskStore.open();
      final task = await _store!.get(widget.taskId);
      if (mounted) {
        setState(() {
          _task = task;
          _error = false;
        });
      }
      if (mounted && widget.launchFinder && !_finderLaunched) {
        _finderLaunched = true;
        await _findPhoto();
      }
    } catch (_) {
      if (mounted) setState(() => _error = true);
    }
  }

  Future<void> _act(Future<void> Function() action,
      {bool exporting = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) await _load();
    } catch (e) {
      if (mounted) showPhotoActionError(context, e, exporting: exporting);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirm(String title, String text) async {
    final l = AppLocalizations.of(context);
    return await showAdaptiveDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog.adaptive(
                    title: Text(title),
                    content: Text(text),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: Text(l.dialogCancel)),
                      FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: Text(l.confirm))
                    ])) ??
        false;
  }

  Future<void> _metadata() async {
    final details = await showDialog<TaskDetails>(
        context: context, builder: (_) => TaskDetailsDialog(task: _task));
    if (details == null || !mounted) return;
    await _act(() async {
      await _store!.updateMetadata(widget.taskId,
          name: details.name,
          notes: details.notes,
          sourceReference: details.reference,
          verifiedDate: details.date);
    });
  }

  Future<void> _findPhoto() async {
    if (_task == null || _store == null || _busy) return;
    final result = await Navigator.push<PhotoFinderResult>(
        context,
        MaterialPageRoute(
            builder: (_) =>
                PhotoFinderPage(taskId: widget.taskId, store: _store!)));
    if (!mounted) return;
    await _load();
    if (result == PhotoFinderResult.manual && mounted) await _source();
  }

  Future<void> _source({bool evidence = false}) async {
    final l = AppLocalizations.of(context);
    if (!evidence &&
        _task!.hasSource &&
        !await _confirm(l.taskReplaceSource, l.taskReplaceWarning)) {
      return;
    }
    if (!mounted) return;
    final XFile? selected;
    try {
      selected = await choosePhotoInput(context, allowCamera: !evidence);
    } catch (e) {
      if (mounted) showPhotoActionError(context, e);
      return;
    }
    final input = selected;
    if (input == null || !mounted) return;
    await _act(() async {
      final bytes = await readBoundedPhoto(input);
      if (evidence) {
        await _store!.setEvidence(widget.taskId, bytes);
      } else {
        await _store!.setSource(widget.taskId, bytes);
      }
    });
  }

  Future<void> _requirement({ApplicationOutput? existing}) async {
    final l = AppLocalizations.of(context);
    if (existing != null &&
        existing.ready &&
        !await _confirm(l.taskEditRequirement, l.taskRequirementsChanged)) {
      return;
    }
    if (!mounted) return;
    final spec = await Navigator.push<PhotoSpec>(
        context,
        MaterialPageRoute(
            builder: (_) => PhotoSpecPickerPage(initialSpec: existing?.spec)));
    if (spec == null || !mounted) return;
    if (existing != null) {
      await _act(() async {
        await _store!
            .updateOutput(widget.taskId, existing.id, spec, existing.fileName);
      });
      return;
    }
    final names = _task!.outputs.map((o) => o.fileName.toLowerCase()).toSet();
    final base = 'photo_${spec.pixelWidth}x${spec.pixelHeight}';
    var name = base;
    for (int i = 2; names.contains(name); i++) {
      name = '${base}_$i';
    }
    String? added;
    await _act(() async {
      final updated = await _store!.addOutput(widget.taskId, spec, name);
      added = updated.outputs.last.id;
    });
    final task = _task;
    if (!mounted ||
        _error ||
        task == null ||
        !task.hasSource ||
        added == null) {
      return;
    }
    final output = task.outputs.where((o) => o.id == added).firstOrNull;
    if (output != null) await _prepare(output);
  }

  Future<void> _rename(ApplicationOutput output) async {
    final name = await showDialog<String>(
        context: context,
        builder: (_) => OutputNameDialog(initialName: output.fileName));
    if (!mounted || name == null || name == output.fileName) return;
    await _act(() async {
      await _store!.renameOutput(widget.taskId, output.id, name);
    });
  }

  Future<void> _preview(ApplicationOutput o) => _act(() async {
        final file = _store!.outputFile(_task!, o);
        if (await file.length() > 30 * 1024 * 1024) throw ArgumentError();
        final bytes = await file.readAsBytes();
        if (!mounted) return;
        await Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => ResultPage(
                    jpgBytes: bytes, spec: o.spec, initialName: o.fileName)));
      });

  Future<void> _prepare(ApplicationOutput output) async {
    final snapshot = _task!;
    if (!snapshot.hasSource) return;
    await _act(() async {
      final file = _store!.sourceFile(snapshot);
      if (!await file.exists()) throw StateError('Missing source');
      if (!mounted) return;
      await Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => EditPage(
                    sourcePath: file.path,
                    spec: output.spec,
                    fixedRequirements: true,
                    initialName: output.fileName,
                    onDelivered: (bytes, spec, name) async {
                      await _store!.saveOutput(
                          snapshot.id, output.id, bytes, spec,
                          fileName: name,
                          expectedRevision: snapshot.tokenFor(output));
                      await ResizeImage(
                              FileImage(_store!.outputFile(snapshot, output)),
                              width: 220)
                          .evict();
                    },
                  )));
    });
  }

  Future<void> _importRequirements() async {
    if (_busy || _task!.outputs.length >= 5) return;
    if (!_task!.hasEvidence) {
      await _source(evidence: true);
    }
    if (!mounted || _task == null || !_task!.hasEvidence) return;
    final snapshot = _task!;
    final result = await Navigator.push<RequirementImportResult>(
        context,
        MaterialPageRoute(
            builder: (_) => RequirementsImportPage(
                imagePath: _store!.evidenceFile(snapshot).path)));
    if (result == null || !mounted) return;
    if (result.manual) {
      await _requirement();
      return;
    }
    await _act(() async {
      await _store!.addConfirmedOutput(
          snapshot.id, result.spec!, result.fileName, result.excerpt,
          expectedEvidenceRevision: snapshot.evidenceRevision);
    });
  }

  Future<void> _reconfirm(ApplicationOutput output) async {
    final l = AppLocalizations.of(context), snapshot = _task!;
    if (!snapshot.hasEvidence) return;
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: Text(l.workflowReconfirm),
                content: SingleChildScrollView(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Image.file(_store!.evidenceFile(snapshot),
                      cacheWidth: 1000,
                      height: 180,
                      errorBuilder: (_, __, ___) => Text(l.taskActionFailed)),
                  Text(
                      '${output.spec.pixelWidth} × ${output.spec.pixelHeight} px · ${output.spec.minFileKb}–${output.spec.maxFileKb == 0 ? "∞" : output.spec.maxFileKb} KB · JPEG'),
                  Text(Tr.of(context).bgName(output.spec.background)),
                  Text(output.requirementSource!.excerpt),
                  Text(l.workflowReconfirmNote)
                ])),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: Text(l.dialogCancel)),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: Text(l.confirm))
                ]));
    if (confirmed != true || !mounted) return;
    await _act(() async {
      await _store!.confirmOutputSource(
          snapshot.id, output.id, output.requirementSource!.excerpt,
          expectedEvidenceRevision: snapshot.evidenceRevision,
          expectedRevision: output.revision);
    });
  }

  Future<void> _overview() async {
    final export = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
            builder: (_) => DeliveryOverviewPage(
                taskId: widget.taskId,
                store: _store!,
                onPrepare: _prepare,
                onEdit: (o) => _requirement(existing: o),
                allowExport: true)));
    if (mounted) await _load();
    if (mounted && export == true && _task?.complete == true) await _export();
  }

  Future<void> _export() async {
    final locale = AppLocalizations.of(context).localeName;
    final box = context.findRenderObject() as RenderBox?;
    final origin =
        box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    await _act(() async {
      final zip = await ApplicationDelivery.build(
          _task!, _store!, await getTemporaryDirectory(), locale);
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      await SharePlus.instance.share(ShareParams(
          files: [XFile(zip.path, mimeType: 'application/zip')],
          sharePositionOrigin: origin));
    }, exporting: true);
  }

  Future<void> _inspect(ApplicationOutput output) async {
    final l = AppLocalizations.of(context);
    await _act(() async {
      final file = _store!.outputFile(_task!, output);
      if (await file.length() > 30 * 1024 * 1024) {
        throw ArgumentError('Image exceeds limit');
      }
      final report = await compute(
          inspectPhotoFileWorker, (await file.readAsBytes(), output.spec));
      if (!mounted) return;
      await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
                  title: Text('${output.fileName}.jpg'),
                  content: SingleChildScrollView(
                      child: SelectableText(report.readable(l.localeName))),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: Text(l.dialogCancel))
                  ]));
    });
  }

  Future<void> _delete() async {
    final l = AppLocalizations.of(context);
    if (!await confirmDeletion(context,
            title: _task!.name,
            message: l.taskDeleteConfirm,
            action: l.taskDelete) ||
        !mounted) {
      return;
    }
    await _act(() async {
      await _store!.delete(widget.taskId);
      if (mounted) Navigator.pop(context);
    });
  }

  Future<void> _options(ApplicationOutput o) async {
    final l = AppLocalizations.of(context);
    final action = await showModalBottomSheet<VoidCallback>(
        context: context,
        showDragHandle: true,
        builder: (ctx) {
          Widget item(IconData icon, String title, VoidCallback fn,
                  {bool danger = false}) =>
              ListTile(
                  leading: Icon(icon),
                  title: Text(title),
                  textColor: danger ? Theme.of(ctx).colorScheme.error : null,
                  onTap: () => Navigator.pop(ctx, fn));
          return SafeArea(
              child: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('${o.fileName}.jpg',
                style: Theme.of(ctx).textTheme.titleMedium),
            if (o.ready) item(Icons.crop, l.taskRedo, () => _prepare(o)),
            item(
                Icons.drive_file_rename_outline, l.setRename, () => _rename(o)),
            item(Icons.tune, l.taskEditRequirement,
                () => _requirement(existing: o)),
            if (o.ready)
              item(Icons.fact_check_outlined, l.resultTitle, () => _inspect(o)),
            if (o.requirementSource != null)
              item(
                  Icons.source_outlined,
                  o.requirementSource!.confirmed
                      ? l.workflowConfirmed
                      : l.workflowStale,
                  () => _reconfirm(o)),
            item(Icons.delete_outline, l.taskRemoveOutput, () async {
              if (await confirmDeletion(context,
                      title: o.fileName,
                      message: l.taskRemoveConfirm,
                      action: l.taskRemoveOutput) &&
                  mounted) {
                await _act(() async {
                  await _store!.removeOutput(widget.taskId, o.id);
                });
              }
            }, danger: true)
          ])));
        });
    if (mounted && !_busy) action?.call();
  }

  Widget _outputCard(ApplicationTask task, ApplicationOutput output,
      AppLocalizations l, Tr tr) {
    final spec = output.spec;
    final ready = output.ready;
    final stale = output.requirementSource?.confirmed == false;
    final theme = Theme.of(context);
    final limit = spec.maxFileKb == 0 ? '∞' : '${spec.maxFileKb}';
    final range = spec.minFileKb > 0
        ? ' · ${spec.minFileKb}–$limit KB'
        : spec.maxFileKb == 0
            ? ''
            : ' · ≤ $limit KB';
    return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Card(
            clipBehavior: Clip.antiAlias,
            child: Row(children: [
              Expanded(
                  child: InkWell(
                      key: ValueKey('open-${output.id}'),
                      onTap: _busy
                          ? null
                          : () => ready
                              ? _preview(output)
                              : task.hasSource
                                  ? _prepare(output)
                                  : _source(),
                      child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 14, 0, 14),
                          child: Row(children: [
                            if (MediaQuery.sizeOf(context).width >= 350 ||
                                MediaQuery.textScalerOf(context).scale(14) <
                                    18) ...[
                              ClipRRect(
                                  borderRadius: BorderRadius.circular(9),
                                  child: SizedBox(
                                      width: 60,
                                      height: 82,
                                      child: ready
                                          ? Image.file(
                                              _store!.outputFile(task, output),
                                              cacheWidth: 220,
                                              fit: BoxFit.contain,
                                              errorBuilder: (_, __, ___) =>
                                                  const Icon(Icons
                                                      .broken_image_outlined))
                                          : ColoredBox(
                                              color: theme.colorScheme
                                                  .surfaceContainerHighest,
                                              child: const Icon(
                                                  Icons.crop_portrait)))),
                              const SizedBox(width: 12)
                            ],
                            Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  Text(
                                      '${tr.specName(spec)} · ${tr.bgName(spec.background)}',
                                      style: theme.textTheme.titleMedium),
                                  Text(
                                      '${spec.pixelWidth} × ${spec.pixelHeight} px$range',
                                      style: theme.textTheme.bodySmall),
                                  Text('${output.fileName}.jpg',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall),
                                  const SizedBox(height: 5),
                                  Row(children: [
                                    Icon(
                                        ready
                                            ? Icons.check_circle_outline
                                            : Icons.pending_outlined,
                                        size: 17,
                                        color: theme.colorScheme.primary),
                                    const SizedBox(width: 5),
                                    Expanded(
                                        child: Text(
                                            ready
                                                ? l.setPreview
                                                : task.hasSource
                                                    ? l.taskPrepare
                                                    : l.taskPending,
                                            style: theme.textTheme.labelLarge
                                                ?.copyWith(
                                                    color: theme
                                                        .colorScheme.primary)))
                                  ]),
                                  if (stale)
                                    Text(l.workflowStale,
                                        style: TextStyle(
                                            color: theme.colorScheme.error))
                                ]))
                          ])))),
              IconButton(
                  key: ValueKey('more-${output.id}'),
                  onPressed: _busy ? null : () => _options(output),
                  tooltip: '${l.finderMore} · ${output.fileName}',
                  icon: const Icon(Icons.more_horiz))
            ])));
  }

  Widget _next(ApplicationTask task, AppLocalizations l) {
    final pending = task.outputs.where((o) => !o.ready).firstOrNull;
    final (icon, title, action) = switch (task) {
      _ when task.outputs.isEmpty => (
          Icons.add,
          l.setAdd,
          () => _requirement()
        ),
      _ when !task.hasSource => (
          Icons.image_outlined,
          l.taskChooseSource,
          () => _source()
        ),
      _ when pending != null => (
          Icons.crop,
          '${l.setNext} · ${Tr.of(context).specName(pending.spec)}',
          () => _prepare(pending)
        ),
      _ => (Icons.folder_zip_outlined, l.setExport, _export)
    };
    return SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(18, 8, 18, 14),
        child: FilledButton.icon(
            key: const Key('task-next'),
            onPressed: _busy ? null : action,
            icon: Icon(icon),
            label:
                Text(_busy ? l.taskBusy : title, textAlign: TextAlign.center)));
  }

  List<Widget> _inputs(ApplicationTask task, AppLocalizations l) => [
        Card(
            child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(l.taskEvidence,
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 8),
                      if (task.hasEvidence)
                        TextButton.icon(
                            icon: const Icon(Icons.image_outlined),
                            label: Text(l.taskViewEvidence),
                            onPressed: () => showDialog<void>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                        actions: [
                                          TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(ctx),
                                              child: Text(
                                                  MaterialLocalizations.of(ctx)
                                                      .closeButtonLabel))
                                        ],
                                        content: InteractiveViewer(
                                            maxScale: 6,
                                            child: Image.file(
                                                _store!.evidenceFile(task),
                                                cacheWidth: 1000,
                                                fit: BoxFit.contain,
                                                errorBuilder: (_, __, ___) =>
                                                    Text(l
                                                        .taskActionFailed)))))),
                      OutlinedButton.icon(
                          onPressed:
                              _busy ? null : () => _source(evidence: true),
                          icon: const Icon(Icons.attach_file),
                          label: Text(l.taskAttachEvidence)),
                      TextButton.icon(
                          onPressed: _busy || task.outputs.length >= 5
                              ? null
                              : _importRequirements,
                          icon: const Icon(Icons.document_scanner_outlined),
                          label: Text(l.workflowExtract)),
                    ]))),
      ];

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context), tr = Tr.of(context);
    final task = _task;
    return Scaffold(
        bottomNavigationBar: task == null || _error ? null : _next(task, l),
        appBar: AppBar(title: Text(l.studioOutputs), actions: [
          if (task != null) ...[
            IconButton(
                onPressed: _busy ? null : _metadata,
                tooltip: l.taskEdit,
                icon: const Icon(Icons.edit_outlined)),
            IconButton(
                onPressed: _busy ? null : _delete,
                tooltip: l.taskDelete,
                icon: const Icon(Icons.delete_outline))
          ],
        ]),
        body: _error
            ? Center(child: TextButton(onPressed: _load, child: Text(l.retry)))
            : task == null
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                    children: [
                        Text(task.name,
                            style: Theme.of(context).textTheme.headlineSmall),
                        const SizedBox(height: 8),
                        Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (task.hasSource || task.outputs.isEmpty)
                                TextButton.icon(
                                    onPressed: _busy ? null : () => _source(),
                                    icon: task.hasSource
                                        ? ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(6),
                                            child: Image.file(
                                                _store!.sourceFile(task),
                                                width: 30,
                                                height: 36,
                                                cacheWidth: 96,
                                                fit: BoxFit.cover,
                                                errorBuilder: (_, __, ___) =>
                                                    const Icon(Icons
                                                        .image_not_supported_outlined)))
                                        : const Icon(Icons.image_outlined),
                                    label: Text(task.hasSource
                                        ? l.taskReplaceSource
                                        : l.taskChooseSource)),
                              TextButton.icon(
                                  key: const Key('task-photo-finder'),
                                  onPressed: _busy ? null : _findPhoto,
                                  icon: const Icon(Icons.image_search_outlined),
                                  label: Text(l.finderTitle))
                            ]),
                        const SizedBox(height: 14),
                        if (task.outputs.isEmpty)
                          Card(
                              child: Padding(
                                  padding: const EdgeInsets.all(18),
                                  child: Text(l.setEmpty)))
                        else ...[
                          Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                    '${task.outputs.where((o) => o.ready).length} / ${task.outputs.length} ${l.taskFilesCount}',
                                    style:
                                        Theme.of(context).textTheme.titleSmall),
                                TextButton.icon(
                                    key: const Key('add-output'),
                                    onPressed: _busy || task.outputs.length >= 5
                                        ? null
                                        : () => _requirement(),
                                    icon: const Icon(Icons.add),
                                    label: Text(l.setAdd))
                              ]),
                          if (task.outputs.length >= 5) Text(l.taskOutputLimit),
                          for (final output in task.outputs)
                            _outputCard(task, output, l, tr)
                        ],
                        if (task.outputs.isNotEmpty)
                          ListTile(
                              key: const Key('task-overview'),
                              leading: const Icon(Icons.fact_check_outlined),
                              title: Text(l.setReview),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: _busy ? null : _overview),
                        ExpansionTile(
                            leading: const Icon(Icons.notes),
                            title: Text(l.setDetails),
                            children: [
                              if (task.hasSource)
                                Image.file(_store!.sourceFile(task),
                                    height: 170,
                                    cacheWidth: 500,
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, __, ___) =>
                                        Text(l.taskInvalidFile)),
                              if (task.notes.isNotEmpty) ...[
                                SelectableText(task.notes),
                                const SizedBox(height: 12)
                              ],
                              if (task.sourceReference.isNotEmpty) ...[
                                Text(l.taskSourceReference,
                                    style:
                                        Theme.of(context).textTheme.labelLarge),
                                SelectableText(task.sourceReference),
                                Text(l.taskReferenceNote,
                                    style:
                                        Theme.of(context).textTheme.bodySmall),
                                const SizedBox(height: 12)
                              ],
                              if (task.verifiedDate.isNotEmpty) ...[
                                Text(
                                    '${l.taskVerifiedDate}: ${task.verifiedDate}'),
                                const SizedBox(height: 12)
                              ],
                              ..._inputs(task, l)
                            ]),
                        if (task.complete)
                          Padding(
                              padding: const EdgeInsets.all(12),
                              child: Text(l.taskExportHint,
                                  style:
                                      Theme.of(context).textTheme.bodySmall)),
                        if (task.outputs.isEmpty)
                          TextButton(
                              onPressed: _busy ? null : _overview,
                              child: Text(l.workflowOverview))
                      ]));
  }
}
