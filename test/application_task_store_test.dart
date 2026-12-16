import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:photoid/services/application_task_store.dart';
import 'package:photoid/services/spec_library.dart';
import 'package:photoid/models/photo_spec.dart';
import 'package:photoid/models/application_task.dart';
import 'photo_file_inspection_test.dart' show requirement;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late ApplicationTaskStore store;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('photoid_tasks_');
    store = ApplicationTaskStore(dir);
  });
  tearDown(() async {
    await dir.delete(recursive: true);
  });
  Uint8List jpeg() =>
      Uint8List.fromList(img.encodeJpg(img.Image(width: 100, height: 140)));
  test(
      'renaming prepared output preserves its JPEG, checks duplicates and rejects stale edits',
      () async {
    final t = await store.createFromSelection(
        name: 'Set', source: jpeg(), spec: requirement(), firstOutput: jpeg());
    final o = t.outputs.single;
    final next = await store.renameOutput(t.id, o.id, 'main');
    expect(next.complete, isTrue);
    expect(next.outputs.single.fileName, 'main');
    expect(await store.outputFile(next, next.outputs.single).readAsBytes(),
        jpeg());
    await expectLater(
        store.saveOutput(t.id, o.id, jpeg(), o.spec,
            expectedRevision: t.tokenFor(o)),
        throwsStateError);
    await store.addOutput(t.id, requirement(), 'copy');
    await expectLater(
        store.renameOutput(t.id, o.id, 'COPY'), throwsArgumentError);
    expect((await store.get(t.id)).outputs.first.fileName, 'main');
  });

  test(
      'saving from preview uses its chosen name without overwriting other files',
      () async {
    final t = await store.createFromSelection(
        name: 'Set', source: jpeg(), spec: requirement());
    await store.addOutput(t.id, requirement(), 'other');
    final o = t.outputs.single;
    await expectLater(
        store.saveOutput(t.id, o.id, jpeg(), o.spec, fileName: 'OTHER'),
        throwsArgumentError);
    expect(await store.outputFile(t, o).exists(), isFalse);
    final updated = await store.saveOutput(t.id, o.id, jpeg(), o.spec,
        fileName: 'my_photo');
    expect(updated.outputs.first.fileName, 'my_photo');
    expect(updated.outputs.first.ready, isTrue);
  });
  test('manual project commits its first JPEG with the source or nothing',
      () async {
    await expectLater(
        store.createFromSelection(
            name: 'Manual',
            source: jpeg(),
            spec: requirement(),
            firstOutput: Uint8List.fromList(
                img.encodeJpg(img.Image(width: 120, height: 140)))),
        throwsStateError);
    expect(await store.list(), isEmpty);
    final t = await store.createFromSelection(
        name: 'Manual',
        source: jpeg(),
        spec: requirement(),
        firstOutput: jpeg());
    expect((await store.get(t.id)).complete, isTrue);
    expect(await store.outputFile(t, t.outputs.single).readAsBytes(), jpeg());
  });
  test('draft adopts chosen KB and background once, preserving fixed outputs',
      () async {
    final t = await store.createFromSelection(
        name: 'Draft', source: jpeg(), spec: requirement());
    final o = t.outputs.single;
    final changed =
        o.spec.copyWith(maxFileKb: 90, background: idPhotoBackgrounds.last);
    await expectLater(
        store.saveOutput(t.id, o.id, jpeg(), changed,
            expectedRevision: t.tokenFor(o)),
        throwsStateError);
    final saved = await store.saveOutput(t.id, o.id, jpeg(), changed,
        expectedRevision: t.tokenFor(o), allowDraftAdjustment: true);
    expect(saved.outputs.single.spec.toJson(), changed.toJson());
    expect(saved.complete, isTrue);
    await expectLater(
        store.saveOutput(t.id, o.id, jpeg(), o.spec,
            expectedRevision: saved.tokenFor(saved.outputs.single),
            allowDraftAdjustment: true),
        throwsStateError);
  });
  test('every bundled size can create and reopen a source-backed record',
      () async {
    final specs = await SpecLibrary.load();
    expect(specs.length, greaterThanOrEqualTo(30));
    for (final spec in specs) {
      final task = await store.createFromSelection(
          name: spec.name, source: jpeg(), spec: spec);
      final restored = await store.get(task.id);
      expect(restored.hasSource, isTrue, reason: spec.id);
      expect(restored.outputs.single.spec.toJson(), spec.toJson(),
          reason: 'Preserve the exact chosen requirements for ${spec.id}');
    }
  });
  test('source selection rejects file-size limits beyond the supported presets',
      () async {
    await expectLater(
        store.createFromSelection(
            name: 'Too large',
            source: jpeg(),
            spec: requirement().copyWith(maxFileKb: 10 * 1024 + 1)),
        throwsArgumentError);
    expect(await store.list(), isEmpty);
  });
  test('finder cannot adopt after source or requirements changed', () async {
    final t = await store.create(name: 'Finder');
    final snapshot = await store.addOutput(t.id, requirement(), 'one');
    final token = sourceSelectionToken(snapshot);
    await store.addOutput(t.id, requirement(), 'two');
    await expectLater(
        store.setSource(t.id, jpeg(), expectedSelectionToken: token),
        throwsStateError);
    expect((await store.get(t.id)).hasSource, isFalse);
    final current = await store.get(t.id);
    await store.setSource(t.id, jpeg(),
        expectedSelectionToken: sourceSelectionToken(current));
    await expectLater(
        store.setSource(t.id, jpeg(),
            expectedSelectionToken: sourceSelectionToken(current)),
        throwsStateError);
    expect((await store.get(t.id)).sourceRevision, 1);
  });
  test('source adoption atomically creates a normal source-backed record',
      () async {
    final task = await store.createFromSelection(
        name: 'One inch', source: jpeg(), spec: requirement());
    expect(task.hasSource, true);
    expect(task.isDemo, false);
    expect(task.outputs.length, 1);
    expect(await store.sourceFile(task).readAsBytes(), jpeg());
    expect((await store.list()).single.id, task.id);
    await expectLater(
        store.createFromSelection(
            name: 'Bad', source: Uint8List(3), spec: requirement()),
        throwsArgumentError);
    expect((await store.list()).length, 1);
  });
  test('failed source publication leaves no visible or staged record',
      () async {
    final failing =
        ApplicationTaskStore(dir, selectionAssetWriter: (file, bytes) async {
      await file.writeAsBytes(bytes);
      throw const FileSystemException('injected write failure');
    });
    await expectLater(
        failing.createFromSelection(
            name: 'Failed', source: jpeg(), spec: requirement()),
        throwsA(isA<FileSystemException>()));
    expect(await store.list(), isEmpty);
    expect(await Directory('${dir.path}/tasks').list().toList(), isEmpty);
  });
  test('delivery snapshot blocks mutations until its work completes', () async {
    final t = await store.create(name: 'Task');
    final entered = Completer<void>();
    final release = Completer<void>();
    final snapshot = store.withTaskSnapshot(t.id, (task) async {
      entered.complete();
      await release.future;
      return task.name;
    });
    await entered.future;
    var changed = false;
    final mutation = store
        .updateMetadata(t.id,
            name: 'Changed', notes: '', sourceReference: '', verifiedDate: '')
        .then((_) => changed = true);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(changed, isFalse);
    release.complete();
    expect(await snapshot, 'Task');
    await mutation;
    expect((await store.get(t.id)).name, 'Changed');
  });
  test(
      'replacing evidence uses a new image path to avoid stale cached screenshots',
      () async {
    final t = await store.create(name: 'Task');
    final first = await store.setEvidence(t.id, jpeg());
    final second = await store.setEvidence(t.id, jpeg());
    expect(
        store.evidenceFile(first).path, isNot(store.evidenceFile(second).path));
    expect(await store.evidenceFile(second).exists(), isTrue);
  });
  test('task metadata, source and multiple requirements survive reopening',
      () async {
    final task = await store.create(
        name: 'Autumn application',
        notes: 'JPEG only',
        sourceReference: 'https://example.com/rules',
        verifiedDate: '2026-10-21');
    await store.setSource(task.id, jpeg());
    await Future.wait([
      store.addOutput(task.id, requirement(), 'one'),
      store.addOutput(task.id, requirement(), 'two')
    ]);
    final reopened = await ApplicationTaskStore(dir).get(task.id);
    expect(reopened.outputs.length, 2);
    expect(reopened.notes, 'JPEG only');
    expect(reopened.verifiedDate, '2026-10-21');
    expect(await store.sourceFile(reopened).readAsBytes(), jpeg());
  });
  test('renaming requirements and replacing source invalidate completed output',
      () async {
    final t = await store.create(name: 'Task');
    await store.setSource(t.id, jpeg());
    final withOutput = await store.addOutput(t.id, requirement(), 'one');
    final output = withOutput.outputs.single;
    await store.saveOutput(t.id, output.id, jpeg(), requirement());
    expect((await store.get(t.id)).outputs.single.ready, isTrue);
    await store.updateOutput(t.id, output.id, requirement(), 'renamed');
    expect((await store.get(t.id)).outputs.single.ready, isFalse);
    await store.saveOutput(t.id, output.id, jpeg(), requirement());
    await store.setSource(t.id, jpeg());
    expect((await store.get(t.id)).outputs.single.ready, isFalse);
  });
  test('unsafe, duplicate names and more than five outputs are rejected',
      () async {
    final t = await store.create(name: 'Task');
    await expectLater(
        store.addOutput(t.id, requirement(), '../evil'), throwsArgumentError);
    await store.addOutput(t.id, requirement(), 'One');
    await expectLater(
        store.addOutput(t.id, requirement(), 'one'), throwsArgumentError);
    for (var i = 1; i < 5; i++) {
      await store.addOutput(t.id, requirement(), 'photo_$i');
    }
    await expectLater(
        store.addOutput(t.id, requirement(), 'six'), throwsStateError);
    await expectLater(store.get('../other'), throwsArgumentError);
  });
  test('changed background or noncompliant bytes cannot complete a requirement',
      () async {
    final t = await store.create(name: 'Task');
    await store.setSource(t.id, jpeg());
    final next = await store.addOutput(t.id, requirement(), 'one');
    await expectLater(
        store.saveOutput(
            t.id, next.outputs.single.id, Uint8List(4), requirement()),
        throwsStateError);
    final changed = requirement()
        .copyWith(background: const SpecBackground('other', 1, 2, 3));
    await expectLater(
        store.saveOutput(t.id, next.outputs.single.id, jpeg(), changed),
        throwsStateError);
  });
  test(
      'corrupt single task is isolated and deleting task preserves external original',
      () async {
    final original = File('${dir.path}/external.jpg');
    await original.writeAsBytes(jpeg());
    final t = await store.create(name: 'Good');
    await store.setSource(t.id, await original.readAsBytes());
    await Directory('${dir.path}/tasks/bad').create(recursive: true);
    await File('${dir.path}/tasks/bad/task.json')
        .writeAsString(jsonEncode({'broken': true}));
    expect((await store.list()).map((t) => t.name), ['Good']);
    await store.delete(t.id);
    expect(await original.exists(), isTrue);
    expect(await store.list(), isEmpty);
  });
}
