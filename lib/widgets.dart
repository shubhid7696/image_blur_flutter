/// Ready-made editor UI, like `img-edito-rust/react` in the React wrapper.
///
/// Use [BlurEditor] as is, or build your own controls around
/// [BlurEditorController] and [BlurEditorCanvas].
library;

export 'img_edito_rust.dart';
export 'src/ui/blur_editor.dart' show BlurEditor;
export 'src/ui/canvas.dart' show BlurEditorCanvas;
export 'src/ui/color_picker.dart' show showBrushColorPicker;
export 'src/ui/controller.dart'
    show BlurEditorController, BlurEditorMode, BlurEditorSettings;
