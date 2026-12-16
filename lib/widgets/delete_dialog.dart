import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';

Future<bool> confirmDeletion(BuildContext context,
    {required String title,
    required String message,
    required String action}) async {
  final cancel = AppLocalizations.of(context).dialogCancel;
  return await showAdaptiveDialog<bool>(
          context: context,
          builder: (ctx) {
            void close(bool result) => Navigator.pop(ctx, result);
            final platform = Theme.of(ctx).platform;
            if (platform == TargetPlatform.iOS ||
                platform == TargetPlatform.macOS) {
              return CupertinoAlertDialog(
                  title: Text(title),
                  content: Text(message),
                  actions: [
                    CupertinoDialogAction(
                        isDefaultAction: true,
                        onPressed: () => close(false),
                        child: Text(cancel)),
                    CupertinoDialogAction(
                        isDestructiveAction: true,
                        onPressed: () => close(true),
                        child: Text(action)),
                  ]);
            }
            return AlertDialog(
                scrollable: true,
                title: Text(title),
                content: Text(message),
                actions: [
                  TextButton(
                      onPressed: () => close(false), child: Text(cancel)),
                  TextButton(
                      style: TextButton.styleFrom(
                          foregroundColor: Theme.of(ctx).colorScheme.error),
                      onPressed: () => close(true),
                      child: Text(action))
                ]);
          }) ??
      false;
}
