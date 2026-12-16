import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../models/photo_spec.dart';

Future<PhotoSpec?> chooseKbRange(BuildContext context, PhotoSpec spec) async {
  final l = AppLocalizations.of(context);
  final values = await showDialog<(String, String)>(
    context: context,
    builder: (_) => _KbRangeDialog(spec: spec),
  );
  if (values == null || !context.mounted) return null;
  final (minText, maxText) = values;
  final minKb = minText.isEmpty ? 0 : int.tryParse(minText);
  final maxKb = maxText.isEmpty ? 0 : int.tryParse(maxText);
  if (minKb == null ||
      maxKb == null ||
      minKb < 0 ||
      maxKb < 0 ||
      minKb > 2048 ||
      maxKb > 10240 ||
      (minKb > 0 && maxKb > 0 && minKb > maxKb)) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l.customInvalid)));
    return null;
  }
  return spec.copyWith(minFileKb: minKb, maxFileKb: maxKb);
}

/// Own controllers until the closing route animation has actually unmounted.
class _KbRangeDialog extends StatefulWidget {
  const _KbRangeDialog({required this.spec});
  final PhotoSpec spec;
  @override
  State<_KbRangeDialog> createState() => _KbRangeDialogState();
}

class _KbRangeDialogState extends State<_KbRangeDialog> {
  late final _min = TextEditingController(
      text: widget.spec.minFileKb == 0 ? '' : '${widget.spec.minFileKb}');
  late final _max = TextEditingController(
      text: widget.spec.maxFileKb == 0 ? '' : '${widget.spec.maxFileKb}');

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      scrollable: true,
      title: Text(l.specKbDialogTitle),
      content: Row(children: [
        Expanded(
            child: TextField(
                controller: _min,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: l.customMinKb))),
        const SizedBox(width: 12),
        Expanded(
            child: TextField(
                controller: _max,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: l.customMaxKb))),
      ]),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l.dialogCancel)),
        FilledButton(
            onPressed: () =>
                Navigator.of(context).pop((_min.text.trim(), _max.text.trim())),
            child: Text(l.confirm)),
      ],
    );
  }
}
