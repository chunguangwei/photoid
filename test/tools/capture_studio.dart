// Engineering renders only; not device screenshots or App Store assets.
// Run: flutter test test/tools/capture_studio.dart --no-pub
import 'dart:io';
import 'package:photoid/services/application_task_store.dart';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:photoid/l10n/app_localizations.dart';
import 'package:photoid/pages/embedding_model_page.dart';
import 'package:photoid/pages/home_page.dart';
import 'package:photoid/pages/photo_finder_page.dart';
import 'package:photoid/services/embedding_model_store.dart';
import 'package:photoid/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../application_workflow_test.dart' show settleFiles;

void main() {
  testWidgets('render design fixes for visual inspection', (tester) async {
    SharedPreferences.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
        appName: 'PhotoID',
        packageName: 'photoid',
        version: '2.0.0',
        buildNumber: '4058',
        buildSignature: '');
    for (final (family, path) in [
      ('ReviewSans', '/System/Library/Fonts/Supplemental/Arial Unicode.ttf'),
      ('Roboto', '/System/Library/Fonts/Supplemental/Arial Unicode.ttf'),
      (
        'MaterialIcons',
        '/opt/homebrew/share/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
      ),
    ]) {
      await (FontLoader(family)
            ..addFont(Future.value(
                ByteData.sublistView(File(path).readAsBytesSync()))))
          .load();
    }
    final dir = (await tester
        .runAsync(() => Directory.systemTemp.createTemp('review_render_')))!;
    addTearDown(() => dir.delete(recursive: true));
    final store =
        (await tester.runAsync(() => EmbeddingModelStore.open(root: dir)))!;
    final out = Directory('build/design-review-studio')
      ..createSync(recursive: true);
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,
        (_) async => throw PlatformException(code: 'storage_unavailable'));
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));
    for (final lang in ['en', 'zh']) {
      for (final (name, page, scale, scrollTo)
          in <(String, Widget, double, Key?)>[
        ('home', const HomePage(), 1, null),
        (
          'sizes',
          PhotoFinderPage(
              store: ApplicationTaskStore(dir), embeddingStore: store),
          1,
          null
        ),
        ('home-large', const HomePage(), 2, const Key('home-photo-finder')),
        ('home-tools-large', const HomePage(), 2, null),
        ('model-missing', EmbeddingModelPage(store: store), 1, null),
        (
          'model-error',
          const EmbeddingModelPage(),
          2,
          const Key('model-retry')
        ),
        (
          'finder-large',
          PhotoFinderPage(embeddingStore: store),
          2,
          const Key('finder-manual')
        ),
      ]) {
        final key = GlobalKey();
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        final theme = photoIdTheme(Brightness.light);
        await tester.pumpWidget(MaterialApp(
          key: UniqueKey(),
          locale: Locale(lang),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: theme.copyWith(
              textTheme: theme.textTheme.apply(fontFamily: 'ReviewSans'),
              filledButtonTheme: FilledButtonThemeData(
                  style: theme.filledButtonTheme.style?.copyWith(
                      textStyle: const WidgetStatePropertyAll(TextStyle(
                          fontFamily: 'ReviewSans',
                          fontSize: 14,
                          fontWeight: FontWeight.w600)))),
              outlinedButtonTheme: OutlinedButtonThemeData(
                  style: theme.outlinedButtonTheme.style?.copyWith(
                      textStyle: const WidgetStatePropertyAll(TextStyle(
                          fontFamily: 'ReviewSans',
                          fontSize: 14,
                          fontWeight: FontWeight.w600)))),
              textButtonTheme: TextButtonThemeData(
                  style: TextButton.styleFrom(
                      textStyle: const TextStyle(fontFamily: 'ReviewSans')))),
          home: RepaintBoundary(key: key, child: page),
        ));
        await settleFiles(tester);
        if (name == 'sizes') {
          await tester.tap(find.byKey(const ValueKey('quick-one_inch')));
          await tester.pumpAndSettle();
        }
        if (name == 'home-tools-large') {
          final l = AppLocalizations.of(tester.element(find.byType(HomePage)));
          await tester.scrollUntilVisible(find.text(l.homeMyAlbum), 200,
              scrollable: find.byType(Scrollable).first);
          await Scrollable.ensureVisible(
              tester.element(find.text(l.homeMyAlbum)),
              alignment: .75);
          await tester.pumpAndSettle();
        }
        if (scrollTo != null) {
          await tester.scrollUntilVisible(find.byKey(scrollTo), 200,
              scrollable: find.byType(Scrollable).first);
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File('${out.path}/$name-$lang.png')
              .writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
        await tester.pumpWidget(const SizedBox());
      }
    }
  });
}
