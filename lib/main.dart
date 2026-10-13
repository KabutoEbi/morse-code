import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:torch_light/torch_light.dart';

import 'morse_codec.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MorseLightApp());
}

class MorseLightApp extends StatelessWidget {
  const MorseLightApp({super.key});

  static const emerald = Color(0xFF009B77);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Morse Light',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: emerald,
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: Colors.white,
        useMaterial3: true,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Color(0xFF263238),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF5F7F7),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Color(0xFFD5DADA)),
          ),
        ),
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;
  final _transmitterKey = GlobalKey<_TransmitterPageState>();
  final _receiverKey = GlobalKey<_ReceiverPageState>();

  void _changeMode(int value) {
    if (value == _index) return;
    if (value == 0) {
      unawaited(_receiverKey.currentState?._shutdownCamera());
    } else {
      unawaited(_transmitterKey.currentState?._stop());
    }
    setState(() => _index = value);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_index == 0 ? '送信' : '受信'),
        centerTitle: true,
        backgroundColor: Colors.transparent,
      ),
      body: IndexedStack(
        index: _index,
        children: [
          TransmitterPage(key: _transmitterKey),
          ReceiverPage(key: _receiverKey),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: SegmentedButton<int>(
          segments: const [
            ButtonSegment(
              value: 0,
              icon: Icon(Icons.flashlight_on_outlined),
              label: Text('送信'),
            ),
            ButtonSegment(
              value: 1,
              icon: Icon(Icons.center_focus_strong),
              label: Text('受信'),
            ),
          ],
          selected: {_index},
          onSelectionChanged: (selection) => _changeMode(selection.first),
          showSelectedIcon: false,
          style: const ButtonStyle(
            minimumSize: WidgetStatePropertyAll(Size.fromHeight(56)),
          ),
        ),
      ),
    );
  }
}

class TransmitterPage extends StatefulWidget {
  const TransmitterPage({super.key});

  @override
  State<TransmitterPage> createState() => _TransmitterPageState();
}

class _TransmitterPageState extends State<TransmitterPage> {
  final _textController = TextEditingController(text: 'SOS');
  static const double _unitMs = 240;
  bool _sending = false;
  bool _lightOn = false;
  String? _error;
  int _generation = 0;

  @override
  void dispose() {
    _generation++;
    unawaited(TorchLight.disableTorch());
    _textController.dispose();
    super.dispose();
  }

  Future<void> _setTorch(bool enabled) async {
    if (enabled) {
      await TorchLight.enableTorch();
    } else {
      await TorchLight.disableTorch();
    }
    if (mounted) setState(() => _lightOn = enabled);
  }

  Future<void> _send() async {
    final words = MorseCodec.encode(_textController.text);
    if (words.isEmpty) {
      setState(() => _error = '送信できる英数字を入力してください');
      return;
    }
    final run = ++_generation;
    setState(() {
      _sending = true;
      _error = null;
    });

    try {
      final unit = Duration(milliseconds: _unitMs.round());
      for (var wi = 0; wi < words.length && run == _generation; wi++) {
        final word = words[wi];
        for (var ci = 0; ci < word.length && run == _generation; ci++) {
          final symbols = word[ci];
          for (var si = 0; si < symbols.length && run == _generation; si++) {
            await _setTorch(true);
            await Future<void>.delayed(unit * (symbols[si] == '.' ? 1 : 3));
            await _setTorch(false);
            if (si < symbols.length - 1) await Future<void>.delayed(unit);
          }
          if (ci < word.length - 1) await Future<void>.delayed(unit * 3);
        }
        if (wi < words.length - 1) await Future<void>.delayed(unit * 7);
      }
    } on Exception catch (error) {
      if (mounted) setState(() => _error = 'ライトを使用できません: $error');
    } finally {
      try {
        await _setTorch(false);
      } on Exception {
        // The operating system may already have released the torch.
      }
      if (mounted && run == _generation) setState(() => _sending = false);
    }
  }

  Future<void> _stop() async {
    _generation++;
    try {
      await _setTorch(false);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      child: Column(
        children: [
          Expanded(
            child: TextField(
              controller: _textController,
              enabled: !_sending,
              textCapitalization: TextCapitalization.characters,
              maxLength: 80,
              maxLines: null,
              expands: true,
              textAlignVertical: TextAlignVertical.top,
              style: Theme.of(context).textTheme.headlineSmall,
              decoration: InputDecoration(
                hintText: 'メッセージを入力\n例: HELLO 2026',
                alignLabelWithHint: true,
                contentPadding: const EdgeInsets.all(20),
                enabledBorder: OutlineInputBorder(
                  borderSide: BorderSide(
                    color: _lightOn
                        ? Theme.of(context).colorScheme.primary
                        : const Color(0xFFD5DADA),
                  ),
                ),
              ),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
            ),
            onPressed: _sending ? _stop : _send,
            icon: Icon(_sending ? Icons.stop_rounded : Icons.flashlight_on),
            label: Text(_sending ? '送信を停止' : '送信'),
          ),
        ],
      ),
    );
  }
}

class ReceiverPage extends StatefulWidget {
  const ReceiverPage({super.key});

  @override
  State<ReceiverPage> createState() => _ReceiverPageState();
}

class _ReceiverPageState extends State<ReceiverPage>
    with WidgetsBindingObserver {
  CameraController? _controller;
  bool _starting = false;
  bool _receiving = false;
  bool _processingFrame = false;
  bool _signalOn = false;
  static const double _threshold = .62;
  static const double _unitMs = 240;
  String _decoded = '';
  String _symbols = '';
  String? _error;
  DateTime? _stateChangedAt;
  DateTime? _lastPulseEndedAt;
  bool _letterCommitted = true;
  bool _wordCommitted = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      unawaited(_shutdownCamera());
    }
  }

  Future<void> _startCamera() async {
    if (_starting) return;
    setState(() {
      _starting = true;
      _error = null;
    });
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw CameraException('notFound', 'カメラがありません');
      final back = cameras.where(
        (camera) => camera.lensDirection == CameraLensDirection.back,
      );
      final controller = CameraController(
        back.isNotEmpty ? back.first : cameras.first,
        ResolutionPreset.low,
        enableAudio: false,
      );
      await controller.initialize();
      await controller.startImageStream(_analyzeFrame);
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _receiving = true;
        _stateChangedAt = DateTime.now();
      });
    } on Exception catch (error) {
      if (mounted) setState(() => _error = 'カメラを開始できません: $error');
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<void> _shutdownCamera() async {
    final controller = _controller;
    _controller = null;
    _receiving = false;
    if (mounted) setState(() {});
    if (controller != null) {
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
      await controller.dispose();
    }
  }

  void _analyzeFrame(CameraImage image) {
    if (_processingFrame || !_receiving) return;
    _processingFrame = true;
    try {
      final value = _centerBrightness(image);
      final now = DateTime.now();
      final on = value >= _threshold;
      _consumeSignal(on, now);
      if (mounted) {
        setState(() => _signalOn = on);
      }
    } finally {
      _processingFrame = false;
    }
  }

  double _centerBrightness(CameraImage image) {
    final plane = image.planes.first;
    final bytes = plane.bytes;
    final pixelStride = plane.bytesPerPixel ?? 1;
    final rowStride = plane.bytesPerRow;
    final left = image.width * 2 ~/ 5;
    final right = image.width * 3 ~/ 5;
    final top = image.height * 2 ~/ 5;
    final bottom = image.height * 3 ~/ 5;
    var total = 0.0;
    var samples = 0;

    for (var y = top; y < bottom; y += 3) {
      for (var x = left; x < right; x += 3) {
        final offset = y * rowStride + x * pixelStride;
        if (offset >= bytes.length) continue;
        if (pixelStride >= 4 && offset + 2 < bytes.length) {
          final b = bytes[offset];
          final g = bytes[offset + 1];
          final r = bytes[offset + 2];
          total += .0722 * b + .7152 * g + .2126 * r;
        } else {
          total += bytes[offset];
        }
        samples++;
      }
    }
    return samples == 0 ? 0 : total / samples / 255;
  }

  void _consumeSignal(bool on, DateTime now) {
    _stateChangedAt ??= now;
    if (on != _signalOn) {
      final elapsed = now.difference(_stateChangedAt!).inMilliseconds;
      if (_signalOn) {
        _symbols += elapsed < _unitMs * 2 ? '.' : '-';
        _lastPulseEndedAt = now;
        _letterCommitted = false;
        _wordCommitted = false;
      }
      _stateChangedAt = now;
    }

    if (!on && _lastPulseEndedAt != null) {
      final silence = now.difference(_lastPulseEndedAt!).inMilliseconds;
      if (!_letterCommitted && silence >= _unitMs * 3) {
        if (_symbols.isNotEmpty) _decoded += MorseCodec.decode(_symbols);
        _symbols = '';
        _letterCommitted = true;
      }
      if (!_wordCommitted && silence >= _unitMs * 7) {
        if (_decoded.isNotEmpty && !_decoded.endsWith(' ')) _decoded += ' ';
        _wordCommitted = true;
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final controller = _controller;
    if (controller != null) unawaited(controller.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      child: Column(
        children: [
          Expanded(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFFF5F7F7),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _signalOn
                      ? Theme.of(context).colorScheme.primary
                      : const Color(0xFFD5DADA),
                  width: _signalOn ? 2 : 1,
                ),
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SelectableText(
                      _decoded.isEmpty ? '—' : _decoded,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    if (_symbols.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        _symbols,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                  ),
                  onPressed: _starting
                      ? null
                      : (_receiving ? _shutdownCamera : _startCamera),
                  icon: Icon(_receiving ? Icons.stop : Icons.camera_alt),
                  label: Text(_receiving ? '受信を停止' : '受信'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
