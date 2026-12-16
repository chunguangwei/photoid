import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photoid/pages/embedding_model_page.dart';
import 'package:photoid/services/embedding_model_store.dart';
import 'application_workflow_test.dart' show host, settleFiles;
import 'embedding_model_store_test.dart' show FakeSource;

class _LoopbackHttp extends HttpOverrides {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('model_page_');
  });
  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    await dir.delete(recursive: true);
  });

  testWidgets('download is unavailable while model storage is opening',
      (tester) async {
    final location = Completer<String>();
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) => location.future);
    await tester.pumpWidget(host(const EmbeddingModelPage()));
    await tester.pump();
    expect(find.byKey(const Key('model-loading')), findsOneWidget);
    expect(find.byKey(const Key('model-download')), findsNothing);
    location.complete(dir.path);
    await settleFiles(tester);
    expect(find.byKey(const Key('model-loading')), findsNothing);
    expect(find.byKey(const Key('model-download')), findsOneWidget);
  });

  testWidgets('storage failure shows recovery and retry restores download',
      (tester) async {
    var unavailable = true;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,
        (_) async {
      if (unavailable) throw PlatformException(code: 'storage_unavailable');
      return dir.path;
    });
    await tester.pumpWidget(host(const EmbeddingModelPage()));
    await settleFiles(tester);
    expect(find.byKey(const Key('model-access-error')), findsOneWidget);
    expect(find.byKey(const Key('model-download')), findsNothing);
    unavailable = false;
    await tester.tap(find.byKey(const Key('model-retry')));
    await settleFiles(tester);
    expect(find.byKey(const Key('model-access-error')), findsNothing);
    expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('model-download')))
            .onPressed,
        isNotNull);
  });

  testWidgets('default routes share the same store', (tester) async {
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => dir.path);
    final stores = await tester.runAsync(() =>
        Future.wait([EmbeddingModelStore.open(), EmbeddingModelStore.open()]));
    expect(stores!.first, same(stores.last));
  });

  testWidgets(
      'back keeps the transfer alive and reopening observes the same progress',
      (tester) async {
    await HttpOverrides.runWithHttpOverrides(() async {
      final server = (await tester
          .runAsync(() => HttpServer.bind(InternetAddress.loopbackIPv4, 0)))!;
      final finish = Completer<void>();
      int requests = 0;
      await tester.runAsync(() async {
        server.listen((req) async {
          requests++;
          final r = req.response
            ..bufferOutput = false
            ..contentLength = 3;
          r.add([97]);
          await r.flush();
          await finish.future;
          r.write('bc');
          await r.close();
        });
      });
      addTearDown(() => server.close(force: true));
      final store = (await tester
          .runAsync(() => EmbeddingModelStore.open(root: dir, sources: [
                'http://127.0.0.1:${server.port}/{path}'
              ], manifest: const [
                EmbeddingFileSpec('model.bin', 3,
                    'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad')
              ])))!;
      await tester.pumpWidget(host(Builder(
          builder: (context) => Scaffold(
              body: TextButton(
                  onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => EmbeddingModelPage(store: store))),
                  child: const Text('Open'))))));
      Future<void> open() async {
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
      }

      await open();
      await tester.tap(find.byKey(const Key('model-download')));
      await settleFiles(tester,
          until: find.byWidgetPredicate(
              (w) => w is LinearProgressIndicator && w.value == 1 / 3));
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(store.status, EmbeddingModelStatus.downloading);
      await open();
      expect(find.text('Pause'), findsOneWidget);
      expect(
          tester
              .widget<LinearProgressIndicator>(
                  find.byType(LinearProgressIndicator))
              .value,
          1 / 3);
      await tester.pageBack();
      await tester.pumpAndSettle();
      finish.complete();
      for (int i = 0;
          i < 200 && store.status == EmbeddingModelStatus.downloading;
          i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump();
      }
      expect(store.status, EmbeddingModelStatus.ready);
      expect(requests, 1);
      await open();
      expect(find.text('Delete model'), findsOneWidget);
    }, _LoopbackHttp());
  });

  testWidgets('installed size uses decimal MB consistently with download size',
      (tester) async {
    final store = await tester.runAsync(() async {
      final s = await EmbeddingModelStore.open(root: dir, manifest: const [
        EmbeddingFileSpec('model.bin', 287000000, 'unused-for-status'),
      ]);
      final file = await s.file('model.bin').open(mode: FileMode.write);
      await file.truncate(287000000);
      await file.close();
      return s;
    });
    await tester.pumpWidget(host(EmbeddingModelPage(store: store)));
    await settleFiles(tester);
    expect(find.text('Installed (287 MB)'), findsOneWidget);
  });

  testWidgets(
      'interrupted download keeps partial data and resume installs the model',
      (tester) async {
    await HttpOverrides.runWithHttpOverrides(() async {
      final source = FakeSource({
        'model.bin': Uint8List.fromList([97, 98, 99])
      });
      source.cutRemaining['model.bin'] = 1;
      await tester.runAsync(source.start);
      addTearDown(source.stop);
      final store = (await tester.runAsync(() => EmbeddingModelStore.open(
            root: dir,
            sources: [source.source],
            manifest: const [
              EmbeddingFileSpec('model.bin', 3,
                  'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad'),
            ],
          )))!;
      await tester.pumpWidget(host(EmbeddingModelPage(store: store)));
      await settleFiles(tester);
      await tester.tap(find.byKey(const Key('model-download')));
      await settleFiles(tester, until: find.text('Resume download'));
      expect(
          find.text(
              'Download interrupted. Check your connection and available storage, then try again.'),
          findsOneWidget);
      expect(find.text('Resume download'), findsOneWidget);
      expect(store.status, EmbeddingModelStatus.partial);
      await tester.tap(find.byKey(const Key('model-download')));
      await settleFiles(tester, until: find.text('Delete model'));
      expect(find.text('Delete model'), findsOneWidget);
      expect(store.status, EmbeddingModelStatus.ready);
      expect(await tester.runAsync(() => store.file('model.bin').readAsBytes()),
          [97, 98, 99]);
    }, _LoopbackHttp());
  });

  testWidgets(
      'delete failure gives recoverable feedback and keeps the installed model',
      (tester) async {
    final store = (await tester.runAsync(() async {
      final s = await EmbeddingModelStore.open(root: dir, manifest: const [
        EmbeddingFileSpec('model.bin', 3, 'unused-for-status'),
      ]);
      await s.file('model.bin').writeAsBytes([1, 2, 3]);
      await Process.run('chmod', ['500', dir.path]);
      return s;
    }))!;
    addTearDown(() => Process.run('chmod', ['700', dir.path]));
    await tester.pumpWidget(host(EmbeddingModelPage(store: store)));
    await settleFiles(tester);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Delete model'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete model'));
    await settleFiles(tester);
    expect(find.text('Could not delete the model. Please try again.'),
        findsOneWidget);
    expect(store.status, EmbeddingModelStatus.ready);
    expect(
        tester
            .widget<OutlinedButton>(
                find.widgetWithText(OutlinedButton, 'Delete model'))
            .onPressed,
        isNotNull);
  });

  for (final lang in ['en', 'zh']) {
    for (final dark in [false, true]) {
      testWidgets(
          'model actions remain reachable at 200% on a narrow phone $lang dark=$dark',
          (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final store =
            await tester.runAsync(() => EmbeddingModelStore.open(root: dir));
        await tester.pumpWidget(
            host(EmbeddingModelPage(store: store), lang: lang, dark: dark));
        await settleFiles(tester);
        final download = find.byKey(const Key('model-download'));
        await tester.scrollUntilVisible(download, 200);
        expect(download.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
