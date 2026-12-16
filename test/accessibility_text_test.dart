import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:photoid/main.dart';
import 'package:photoid/l10n/app_localizations.dart';
import 'package:photoid/pages/home_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'application_workflow_test.dart' show host;

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
        appName: 'PhotoID',
        packageName: 'photoid',
        version: '1.2.0',
        buildNumber: '55',
        buildSignature: '');
  });

  testWidgets('production app honors 200% system text for home actions',
      (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(const PhotoIdApp());
    await tester.tap(find.byKey(const Key('startup-continue')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final context = tester.element(find.byType(HomePage));
    expect(MediaQuery.textScalerOf(context).scale(16), 32);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    for (final lang in ['zh', 'en']) {
      testWidgets(
          'studio photos stay visible across folding and text changes ($platform, $lang)',
          (tester) async {
        debugDefaultTargetPlatformOverride = platform;
        try {
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          tester.view.physicalSize = const Size(346, 781);
          await tester.pumpWidget(host(const HomePage(), lang: lang));
          for (final size in [
            const Size(346, 781),
            const Size(768, 810),
            const Size(320, 640),
            const Size(349, 760),
            const Size(350, 760),
            const Size(280, 680),
            const Size(346, 781)
          ]) {
            tester.view.physicalSize = size;
            for (final scale in [1.0, 1.3, 2.0]) {
              tester.platformDispatcher.textScaleFactorTestValue = scale;
              await tester.pumpAndSettle();
              final photos = find.byKey(const Key('studio-portraits'));
              final start = find.byKey(const Key('home-photo-finder'));
              expect(photos, findsOneWidget);
              expect(find.descendant(of: photos, matching: find.byType(Image)),
                  findsNWidgets(2));
              final rect = tester.getRect(photos);
              expect(rect.left, greaterThanOrEqualTo(0));
              expect(rect.right, lessThanOrEqualTo(size.width));
              expect(
                  rect.bottom, lessThanOrEqualTo(tester.getTopLeft(start).dy));
              if (scale == 1) {
                expect(rect.top, greaterThanOrEqualTo(0));
                expect(rect.bottom,
                    lessThan(tester.getTopLeft(find.byType(NavigationBar)).dy));
              }
              expect(tester.takeException(), isNull, reason: '$size at $scale');
            }
          }
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      });
    }
  }

  for (final lang in ['en', 'zh']) {
    testWidgets(
        'home tool labels stay readable at 200% on a narrow phone ($lang)',
        (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(host(const HomePage(), lang: lang));
      await tester.pumpAndSettle();
      final l = AppLocalizations.of(tester.element(find.byType(HomePage)));
      for (final label in [
        l.studioSize,
        l.homeChangeBg,
        l.homeChangeKb,
        l.homeMyAlbum
      ]) {
        final text = find.text(label);
        await tester.scrollUntilVisible(text, 200,
            scrollable: find.byType(Scrollable).first);
        await tester.pumpAndSettle();
        final paragraph = tester.renderObject<RenderParagraph>(
            find.descendant(of: text, matching: find.byType(RichText)));
        expect(paragraph.didExceedMaxLines, isFalse,
            reason: 'Primary tool names must not be truncated by fixed cards');
      }
      expect(tester.takeException(), isNull);
    });
  }
}
