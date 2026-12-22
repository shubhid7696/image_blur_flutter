import 'package:material_ui/material_ui.dart';

import 'strings.dart';

const _swatches = [
  Color(0xFFFF0000),
  Color(0xFFFF9800),
  Color(0xFFFFEB3B),
  Color(0xFF4CAF50),
  Color(0xFF2196F3),
  Color(0xFF9C27B0),
  Color(0xFF000000),
  Color(0xFFFFFFFF),
];

/// Asks for a brush colour; returns [initial] if the dialog is dismissed.
Future<Color> showBrushColorPicker(BuildContext context, Color initial) async {
  var hsv = HSVColor.fromColor(initial);
  final picked = await showDialog<Color>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        Widget slider(
          String label,
          double value,
          double max,
          HSVColor Function(double) change,
        ) => Row(
          children: [
            SizedBox(width: 90, child: Text(label)),
            Expanded(
              child: Slider(
                max: max,
                value: value,
                semanticFormatterCallback: (v) => '$label ${v.round()}',
                onChanged: (v) => setState(() => hsv = change(v)),
              ),
            ),
          ],
        );
        return AlertDialog(
          title: const Text(EditorStrings.colour),
          content: SizedBox(
            width: 320,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(height: 40, color: hsv.toColor()),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final color in _swatches)
                      InkWell(
                        onTap: () =>
                            setState(() => hsv = HSVColor.fromColor(color)),
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.grey),
                          ),
                        ),
                      ),
                  ],
                ),
                slider(EditorStrings.hue, hsv.hue, 360, hsv.withHue),
                slider(
                  EditorStrings.saturation,
                  hsv.saturation,
                  1,
                  hsv.withSaturation,
                ),
                slider(EditorStrings.brightness, hsv.value, 1, hsv.withValue),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text(EditorStrings.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, hsv.toColor()),
              child: const Text(EditorStrings.done),
            ),
          ],
        );
      },
    ),
  );
  return picked ?? initial;
}
