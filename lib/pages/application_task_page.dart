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
    final name = await showDialog<String>(
        context: context,
        builder: (_) => OutputNameDialog(
            initialName:
                existing?.fileName ?? 'photo_${_task!.outputs.length + 1}'));
    if (name == null || !mounted) return;
    await _act(() async {
      if (existing == null) {
        await _store!.addOutput(widget.taskId, spec, name);
      } else {
        await _store!.updateOutput(widget.taskId, existing.id, spec, name);
      }
    });
  }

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
                    onDelivered: (bytes, spec) async {
                      await _store!.saveOutput(
                          snapshot.id, output.id, bytes, spec,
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
    if (!await _confirm(l.taskDelete, l.taskDeleteConfirm) || !mounted) return;
    await _act(() async {
      await _store!.delete(widget.taskId);
      if (mounted) Navigator.pop(context);
    });
  }

  Widget _outputCard(ApplicationTask task, ApplicationOutput output,
      AppLocalizations l, Tr tr) {
    final spec = output.spec;
    return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  InkWell(
                      onTap: _busy || !task.hasSource
                          ? null
                          : () => _prepare(output),
                      child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(children: [
                            if (output.ready) ...[
                              ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.file(
                                      _store!.outputFile(task, output),
                                      width: 74,
                                      height: 102,
                                      cacheWidth: 220,
                                      fit: BoxFit.contain,
                                      errorBuilder: (_, __, ___) => const Icon(
                                          Icons.broken_image_outlined))),
                              const SizedBox(width: 14)
                            ],
                            Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  Text(
                                      '${tr.specName(spec)} · ${tr.bgName(spec.background)}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium),
                                  const SizedBox(height: 4),
                                  Text('${output.fileName}.jpg',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis),
                                  Text(
                                      '${spec.pixelWidth} × ${spec.pixelHeight} px · ${spec.minFileKb}–${spec.maxFileKb == 0 ? "∞" : spec.maxFileKb} KB',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall),
                                  const SizedBox(height: 6),
                                  Row(children: [
                                    Icon(
                                        output.ready
                                            ? Icons.check_circle_outline
                                            : Icons.pending_outlined,
                                        size: 18,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary),
                                    const SizedBox(width: 6),
                                    Expanded(
                                        child: Text(output.ready
                                            ? l.taskReady
                                            : l.taskPending))
                                  ])
                                ])),
                            const Icon(Icons.chevron_right)
                          ]))),
                  Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Wrap(spacing: 6, children: [
                        TextButton(
                            onPressed: _busy || !task.hasSource
                                ? null
                                : () => _prepare(output),
                            child: Text(
                                output.ready ? l.taskRedo : l.taskPrepare)),
                        if (output.requirementSource != null)
                          TextButton(
                              onPressed:
                                  _busy ? null : () => _reconfirm(output),
                              child: Text(output.requirementSource!.confirmed
                                  ? l.workflowConfirmed
                                  : l.workflowStale)),
                        TextButton(
                            onPressed: _busy
                                ? null
                                : () => _requirement(existing: output),
                            child: Text(l.taskEditRequirement)),
                        if (output.ready)
                          TextButton(
                              onPressed: _busy ? null : () => _inspect(output),
                              child: Text(l.resultTitle)),
                        IconButton(
                            tooltip: l.taskRemoveOutput,
                            onPressed: _busy
                                ? null
                                : () async {
                                    if (await _confirm(l.taskRemoveOutput,
                                            l.taskRemoveConfirm) &&
                                        mounted) {
                                      await _act(() async {
                                        await _store!.removeOutput(
                                            widget.taskId, output.id);
                                      });
                                    }
                                  },
                            icon: const Icon(Icons.delete_outline))
                      ]))
                ])));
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
                                    content: Image.file(
                                        _store!.evidenceFile(task),
                                        cacheWidth: 1000,
                                        fit: BoxFit.contain,
                                        errorBuilder: (_, __, ___) =>
                                            Text(l.taskActionFailed))))),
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
        const SizedBox(height: 16),
        Card(
            child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(l.taskOriginal,
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 12),
                      if (task.hasSource) ...[
                        Image.file(_store!.sourceFile(task),
                            height: 170,
                            cacheWidth: 500,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) =>
                                Text(l.taskInvalidFile)),
                        const SizedBox(height: 12)
                      ],
                      OutlinedButton.icon(
                          onPressed: _busy ? null : () => _source(),
                          icon: const Icon(Icons.add_photo_alternate_outlined),
                          label: Text(task.hasSource
                              ? l.taskReplaceSource
                              : l.taskChooseSource)),
                      if (!task.hasSource)
                        Text(l.taskNoSource,
                            style: Theme.of(context).textTheme.bodySmall),
                    ]))),
        const SizedBox(height: 24),
      ];

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context), tr = Tr.of(context);
    final task = _task;
    return Scaffold(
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
                        OutlinedButton.icon(
                            onPressed: _busy ? null : _overview,
                            icon: const Icon(Icons.fact_check_outlined),
                            label: Text(l.workflowOverview)),
                        const SizedBox(height: 12),
                        Text(task.name,
                            style: Theme.of(context).textTheme.headlineMedium),
                        const SizedBox(height: 12),
                        if (task.notes.isNotEmpty) ...[
                          SelectableText(task.notes),
                          const SizedBox(height: 12)
                        ],
                        if (task.sourceReference.isNotEmpty) ...[
                          Text(l.taskSourceReference,
                              style: Theme.of(context).textTheme.labelLarge),
                          SelectableText(task.sourceReference),
                          Text(l.taskReferenceNote,
                              style: Theme.of(context).textTheme.bodySmall),
                          const SizedBox(height: 12)
                        ],
                        if (task.verifiedDate.isNotEmpty) ...[
                          Text('${l.taskVerifiedDate}: ${task.verifiedDate}'),
                          const SizedBox(height: 12)
                        ],
                        if (task.hasSource)
                          ExpansionTile(
                              title: Text(l.taskOriginal),
                              subtitle: Text(l.taskEvidence),
                              leading: const Icon(Icons.photo_library_outlined),
                              children: _inputs(task, l))
                        else ...[
                          ..._inputs(task, l),
                        ],
                        TextButton.icon(
                            key: const Key('task-photo-finder'),
                            onPressed: _busy ? null : _findPhoto,
                            icon: const Icon(Icons.image_search_outlined),
                            label: Text(l.finderTitle)),
                        Text(l.taskOutputs,
                            style: Theme.of(context).textTheme.titleLarge),
                        const SizedBox(height: 8),
                        Text(
                            '${task.outputs.where((o) => o.ready).length} / ${task.outputs.length} ${l.taskFilesCount}'),
                        const SizedBox(height: 12),
                        if (task.outputs.isEmpty)
                          Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: Text(l.taskNoOutputs)),
                        for (final output in task.outputs)
                          _outputCard(task, output, l, tr),
                        OutlinedButton.icon(
                            key: const Key('add-output'),
                            onPressed: _busy || task.outputs.length >= 5
                                ? null
                                : () => _requirement(),
                            icon: const Icon(Icons.add),
                            label: Text(l.taskAddOutput)),
                        const SizedBox(height: 8),
                        Text(l.taskOutputLimit,
                            style: Theme.of(context).textTheme.bodySmall),
                        const SizedBox(height: 24),
                        Text(l.taskExportHint),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                            onPressed: _busy || !task.complete ? null : _export,
                            icon: const Icon(Icons.folder_zip_outlined),
                            label: Text(_busy ? l.taskBusy : l.taskExport)),
                        const SizedBox(height: 12),
                        Text(l.checkScope,
                            style: Theme.of(context).textTheme.bodySmall),
                        if (_busy)
                          const Padding(
                              padding: EdgeInsets.all(12),
                              child:
                                  Center(child: CircularProgressIndicator())),
                      ]));
  }
}
