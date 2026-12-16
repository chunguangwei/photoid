import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:flutter/cupertino.dart' show CupertinoDialogAction;
import 'package:photoid/widgets/delete_dialog.dart';
import 'package:photoid/pages/application_task_page.dart';
import 'dart:async';
import 'dart:io';
import 'package:photoid/pages/photo_finder_page.dart';
import 'package:photoid/services/application_task_store.dart';
import 'package:photoid/services/photo_finder_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photoid/pages/photo_check_page.dart';
import 'package:photoid/pages/photo_spec_picker_page.dart';
import 'package:photoid/widgets/kb_range_dialog.dart';
import 'package:photoid/services/spec_library.dart';
import 'package:photoid/l10n/app_localizations.dart';
import 'application_workflow_test.dart' show host, settleFiles;

class _FolderChooser implements FinderGateway {
  final selection = Completer<dynamic>();
  @override
  Future<dynamic> call(String method, Map<String, dynamic> args) =>
      selection.future;
}

void main() {
  testWidgets('iOS marks deletion destructive and cancellation as default',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      bool? result;
      await tester.pumpWidget(host(Builder(
          builder: (ctx) => Scaffold(
              body: TextButton(
                  onPressed: () async {
                    result = await confirmDeletion(ctx,
                        title: 'Photo',
                        message: 'Only this copy',
                        action: 'Delete');
                  },
                  child: const Text('Open'))))));
      for (final action in ['Cancel', 'Delete']) {
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(
            tester
                .widget<CupertinoDialogAction>(
                    find.widgetWithText(CupertinoDialogAction, 'Cancel'))
                .isDefaultAction,
            isTrue);
        expect(
            tester
                .widget<CupertinoDialogAction>(
                    find.widgetWithText(CupertinoDialogAction, 'Delete'))
                .isDestructiveAction,
            isTrue);
        await tester.tap(find.text(action));
        await tester.pumpAndSettle();
        expect(result, action == 'Delete');
      }
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets(
      'attached requirements can be enlarged and closed without dismissing the task',
      (tester) async {
    final dir =
        (await tester.runAsync(() => Directory.systemTemp.createTemp()))!;
    addTearDown(() => dir.delete(recursive: true));
    final store = ApplicationTaskStore(dir);
    final task = (await tester.runAsync(() async {
      final t = await store.create(name: 'Test');
      return store.setEvidence(
          t.id, await File('assets/demo/requirements-zh.png').readAsBytes());
    }))!;
    await tester
        .pumpWidget(host(ApplicationTaskPage(store: store, taskId: task.id)));
    await settleFiles(tester);
    await tester.tap(find.text('Notes and requirements'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('View screenshot'));
    await tester.tap(find.text('View screenshot'));
    await settleFiles(tester);
    expect(find.byType(InteractiveViewer), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsNothing);
    expect(find.byType(ApplicationTaskPage), findsOneWidget);
  });

  testWidgets(
      'folder selection has indeterminate progress before a count exists',
      (tester) async {
    final dir =
        (await tester.runAsync(() => Directory.systemTemp.createTemp()))!;
    addTearDown(() => dir.delete(recursive: true));
    final gateway = _FolderChooser();
    await tester.pumpWidget(host(
        PhotoFinderPage(store: ApplicationTaskStore(dir), gateway: gateway)));
    await settleFiles(tester);
    final button = find.byKey(const Key('finder-folder'));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.textContaining('0/0'), findsNothing);
    gateway.selection.complete(null);
    await tester.pumpAndSettle();
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  test('KB limits support preset defaults and reject reversed bounds', () {
    expect(parseKbRange('0', '10240'), (0, 10240));
    expect(parseKbRange('', ''), (0, 0));
    expect(parseKbRange('20', ''), (20, 0));
    for (final pair in [
      ('10', '5'),
      ('2049', ''),
      ('-1', '20'),
      ('', '10241'),
      ('xyz', '5')
    ]) {
      expect(parseKbRange(pair.$1, pair.$2), isNull);
    }
  });
  testWidgets('dimension search has an empty state and can be cleared',
      (tester) async {
    await tester.pumpWidget(host(const PhotoSpecPickerPage()));
    await tester.pumpAndSettle();
    final field = find.byKey(const Key('spec-search'));
    final one = find.byKey(const Key('preset-one_inch'));
    for (final query in ['295×413', '295 X 413', '295*413', '295 413']) {
      await tester.enterText(field, query);
      await tester.pumpAndSettle();
      expect(one, findsOneWidget);
    }
    await tester.enterText(field, '999x999');
    await tester.pumpAndSettle();
    expect(find.textContaining('No matching'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.clear));
    await tester.pumpAndSettle();
    expect(one, findsOneWidget);
  });
  testWidgets(
      'file check can use preset and customize without invalid defaults',
      (tester) async {
    await tester.pumpWidget(host(const PhotoCheckPage(), lang: 'zh'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('选择尺寸或自定义'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('preset-one_inch')));
    await tester.pumpAndSettle();
    expect(find.textContaining('295 × 413'), findsOneWidget);
    await tester.tap(find.text('选择证件照尺寸'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('spec-custom')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('创建并使用'));
    await tester.tap(find.text('创建并使用'));
    await tester.pumpAndSettle();
    expect(find.textContaining('295 × 413'), findsOneWidget);
  });
  testWidgets('invalid KB input keeps dialog open for correction',
      (tester) async {
    final spec = (await SpecLibrary.load()).first;
    await tester.pumpWidget(host(Builder(
        builder: (ctx) => Scaffold(
            body: TextButton(
                onPressed: () => chooseKbRange(ctx, spec),
                child: const Text('Open'))))));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final confirm = find.text(
        AppLocalizations.of(tester.element(find.byType(AlertDialog))).confirm);
    await tester.enterText(find.byType(TextField).first, '100');
    await tester.enterText(find.byType(TextField).last, '20');
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '10');
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });
}
