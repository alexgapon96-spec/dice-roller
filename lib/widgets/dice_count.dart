import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../dice/geometry.dart';
import 'picker_tiles.dart';

const maxDice = 20;

class DiceCount extends StatelessWidget {
  const DiceCount({super.key, required this.count, required this.type, required this.onChanged});

  final int count;
  final DieType type;
  final ValueChanged<int>? onChanged;

  Future<void> _edit(BuildContext context) async {
    final value = await showDialog<int>(context: context, builder: (_) => _CountDialog(count));
    if (value != null && context.mounted) onChanged?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: sheetColor,
      borderRadius: BorderRadius.circular(24),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Remove die',
            icon: const Icon(Icons.remove),
            onPressed: count > 1 && onChanged != null ? () => onChanged!(count - 1) : null,
          ),
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(80, 48), foregroundColor: labelColor),
            onPressed: onChanged == null ? null : () => _edit(context),
            child: Text(
              '$count${type.label}',
              semanticsLabel: 'Number of dice: $count, ${type.label}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
          ),
          IconButton(
            tooltip: 'Add die',
            icon: const Icon(Icons.add),
            onPressed: count < maxDice && onChanged != null ? () => onChanged!(count + 1) : null,
          ),
        ],
      ),
    );
  }
}

class _CountDialog extends StatefulWidget {
  const _CountDialog(this.count);
  final int count;

  @override
  State<_CountDialog> createState() => _CountDialogState();
}

class _CountDialogState extends State<_CountDialog> {
  late final input = TextEditingController(text: widget.count.toString())
    ..selection = TextSelection(baseOffset: 0, extentOffset: widget.count.toString().length);

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final value = int.tryParse(input.text);
    final valid = value != null && value >= 1 && value <= maxDice;
    void submit() {
      if (valid) Navigator.pop(context, value);
    }

    return AlertDialog(
      backgroundColor: sheetColor,
      scrollable: true,
      title: const Text('Number of dice'),
      content: TextField(
        autofocus: true,
        controller: input,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => submit(),
        decoration: InputDecoration(helperText: '1–$maxDice', errorText: valid ? null : 'Enter 1–$maxDice'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: valid ? submit : null, child: const Text('Set')),
      ],
    );
  }
}
