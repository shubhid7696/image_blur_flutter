import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:img_edito_rust/img_edito_rust.dart';
import 'package:material_ui/material_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await init();
  runApp(const ExampleApp());
}

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'img_edito_rust Example',
      theme: ThemeData(colorSchemeSeed: Colors.blueGrey, useMaterial3: true),
      home: const EditorDemoPage(),
    );
  }
}

class EditorDemoPage extends StatefulWidget {
  const EditorDemoPage({super.key});

  @override
  State<EditorDemoPage> createState() => _EditorDemoPageState();
}

class _EditorDemoPageState extends State<EditorDemoPage> {
  ImageEditor? _editor;
  ui.Image? _preview;
  double _sigma = 6.0;
  bool _busy = false;
  String? _status;
  String? _errorCode;

  @override
  void initState() {
    super.initState();
    _loadSample();
  }

  @override
  void dispose() {
    _editor?.dispose();
    _preview?.dispose();
    super.dispose();
  }

  Future<void> _loadSample() async {
    await _runAction(() async {
      await _editor?.dispose();
      final bytes = await _createSamplePng(160, 120);
      final editor = await ImageEditor.open(bytes);
      _editor = editor;
      await _refreshPreview();
      _status = 'Loaded ${editor.width}x${editor.height} (${editor.mimeType})';
    });
  }

  Future<void> _refreshPreview() async {
    final editor = _editor;
    if (editor == null) return;
    final frame = await editor.preview();
    final image = await _decodeRgba(frame);
    if (!mounted) {
      image.dispose();
      return;
    }
    _preview?.dispose();
    _preview = image;
  }

  Future<void> _runAction(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _errorCode = null;
    });
    try {
      await action();
    } on ImageEditorException catch (e) {
      _errorCode = '${e.code}: ${e.message}';
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  Future<ui.Image> _decodeRgba(ImageFrame frame) {
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      frame.pixels,
      frame.width,
      frame.height,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    return completer.future;
  }

  Future<Uint8List> _createSamplePng(int width, int height) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      Paint()..color = const Color(0xFF1E293B),
    );
    canvas.drawCircle(
      Offset(width * 0.35, height * 0.45),
      28,
      Paint()..color = const Color(0xFF38BDF8),
    );
    canvas.drawRect(
      Rect.fromLTWH(width * 0.55, height * 0.25, 48, 56),
      Paint()..color = const Color(0xFFF59E0B),
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  }

  @override
  Widget build(BuildContext context) {
    final editor = _editor;
    return Scaffold(
      appBar: AppBar(title: const Text('img_edito_rust Example')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            if (_errorCode != null)
              Text(_errorCode!, style: const TextStyle(color: Colors.red)),
            if (_status != null) Text(_status!),
            const SizedBox(height: 12),
            Expanded(
              child: Center(
                child: _preview == null
                    ? const CircularProgressIndicator()
                    : RawImage(image: _preview, fit: BoxFit.contain),
              ),
            ),
            Slider(
              min: 1,
              max: 30,
              value: _sigma,
              label: _sigma.toStringAsFixed(1),
              onChanged: (v) => setState(() => _sigma = v),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton(
                  onPressed: _busy || editor == null
                      ? null
                      : () => _runAction(() async {
                          await editor.blur(_sigma);
                          await _refreshPreview();
                          _status = 'Blurred with sigma ${_sigma.toStringAsFixed(1)}';
                        }),
                  child: const Text('Blur'),
                ),
                ElevatedButton(
                  onPressed: _busy || editor == null
                      ? null
                      : () => _runAction(() async {
                          await editor.rotateLeft();
                          await _refreshPreview();
                          _status = 'Size: ${editor.width}x${editor.height}';
                        }),
                  child: const Text('Rotate Left'),
                ),
                ElevatedButton(
                  onPressed: _busy || editor == null
                      ? null
                      : () => _runAction(() async {
                          await editor.rotateRight();
                          await _refreshPreview();
                          _status = 'Size: ${editor.width}x${editor.height}';
                        }),
                  child: const Text('Rotate Right'),
                ),
                ElevatedButton(
                  onPressed: _busy || editor == null || !editor.canUndo
                      ? null
                      : () => _runAction(() async {
                          await editor.undo();
                          await _refreshPreview();
                        }),
                  child: const Text('Undo'),
                ),
                ElevatedButton(
                  onPressed: _busy || editor == null || !editor.canReset
                      ? null
                      : () => _runAction(() async {
                          await editor.reset();
                          await _refreshPreview();
                        }),
                  child: const Text('Reset'),
                ),
                ElevatedButton(
                  onPressed: _busy || editor == null
                      ? null
                      : () => _runAction(() async {
                          final exported = await editor.export();
                          _status =
                              'Exported ${exported.bytes.length} bytes (${exported.mimeType})';
                        }),
                  child: const Text('Export'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
