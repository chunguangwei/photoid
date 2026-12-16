import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../models/photo_spec.dart';

Future<PhotoSpec?> chooseKbRange(BuildContext context, PhotoSpec spec) async {
  final range = await showDialog<(int, int)>(
    context: context,
    builder: (_) => _KbRangeDialog(spec: spec),
  );
  if (range == null || !context.mounted) return null;
  return spec.copyWith(minFileKb: range.$1, maxFileKb: range.$2);
}

(int, int)? parseKbRange(String minimum, String maximum) {
  final min = minimum.trim().isEmpty ? 0 : int.tryParse(minimum.trim());
  final max = maximum.trim().isEmpty ? 0 : int.tryParse(maximum.trim());
  if (min == null ||
      max == null ||
      min < 0 ||
      min > 2048 ||
      max < 0 ||
      max > 10240 ||
      (max > 0 && min > max)) {
    return null;
  }
  return (min, max);
}

/// Own controllers until the closing route animation has actually unmounted.
class _KbRangeDialog extends StatefulWidget {
  const _KbRangeDialog({required this.spec});
  final PhotoSpec spec;
  @override
  State<_KbRangeDialog> createState() => _KbRangeDialogState();
}

class _KbRangeDialogState extends State<_KbRangeDialog> {
  bool _invalid = false;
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
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(
            controller: _min,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: l.customMinKb)),
        const SizedBox(height: 12),
        TextField(
            controller: _max,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: l.customMaxKb)),
        const SizedBox(height: 12),
        Text(l.kbRangeHint,
            style: TextStyle(
                color: _invalid ? Theme.of(context).colorScheme.error : null)),
      ]),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l.dialogCancel)),
        FilledButton(
            onPressed: () {
              final range = parseKbRange(_min.text, _max.text);
              if (range == null) {
                setState(() => _invalid = true);
                return;
              }
              Navigator.of(context).pop(range);
            },
            child: Text(l.confirm)),
      ],
    );
  }
}
