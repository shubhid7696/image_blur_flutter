/// Text shown by the ready-made editor widgets.
abstract final class EditorStrings {
  static const hideOptions = 'Hide options';
  static const showOptions = 'Show options';
  static const rotateLeft = 'Rotate left';
  static const rotateRight = 'Rotate right';
  static const crop = 'Crop';
  static const applyCrop = 'Apply crop';
  static const cancel = 'Cancel';
  static const undo = 'Undo';
  static const reset = 'Reset';
  static const save = 'Save';
  static const zoomIn = 'Zoom in';
  static const zoomOut = 'Zoom out';
  static const move = 'Move';
  static const paint = 'Paint';
  static const blur = 'Blur';
  static const colour = 'Colour';
  static const maxLayers = 'Max layers';
  static const openAnyway = 'Open anyway';
  static const done = 'Done';
  static const hue = 'Hue';
  static const saturation = 'Saturation';
  static const brightness = 'Brightness';

  static String dotSize(int px) => 'Dot size (${px}px)';
  static String blurLevel(int level) => 'Blur level ($level)';
  static String opacity(int percent) => 'Colour opacity ($percent%)';
  static String undoHint(int steps) => 'Undo works for the last $steps steps';
  static String largeImage(int bytes) =>
      'This image is large (${(bytes / 1048576).toStringAsFixed(1)} MiB) and '
      'may be slow or run out of memory on weak devices.';
}
