import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photoid/pages/splash_page.dart';
import 'application_workflow_test.dart' show host;

void main() {
  for (final dark in [false, true]) {
    testWidgets('home restores readable status bar after intro dark=$dark',
        (tester) async {
      tester.view.padding = FakeViewPadding(top: 24);
      tester.view.viewPadding = FakeViewPadding(top: 24);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(host(const SplashPage(), dark: dark));
      await tester.pump(const Duration(milliseconds: 100));
      expect(SystemChrome.latestStyle?.statusBarBrightness, Brightness.dark,
          reason: 'The original intro uses light text on its dark background.');
      await tester.tap(find.byKey(const Key('startup-continue')));
      await tester.pumpAndSettle();
      expect(SystemChrome.latestStyle?.statusBarBrightness,
          dark ? Brightness.dark : Brightness.light,
          reason:
              'Home must replace the intro status style for its background.');
    });
  }
}
