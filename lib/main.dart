import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:torch_light/torch_light.dart';

import 'camera_light_meter.dart';
import 'morse_codec.dart';
import 'morse_light_detector.dart';

const _morseUnit = Duration(milliseconds: 240);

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
      const unit = _morseUnit;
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
  final _detector = MorseLightDetector(unit: _morseUnit);
  final _frameClock = Stopwatch();
  CameraController? _controller;
  bool _starting = false;
  bool _stopping = false;
  int _cameraGeneration = 0;
  String? _error;

  bool get _receiving => _controller != null;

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
    if (_starting || _stopping || _receiving) return;
    final generation = ++_cameraGeneration;
    CameraController? opening;
    setState(() {
      _starting = true;
      _error = null;
    });
    try {
      final cameras = await availableCameras();
      if (!mounted || generation != _cameraGeneration) return;
      if (cameras.isEmpty) throw CameraException('notFound', 'カメラがありません');
      final back = cameras.where(
        (camera) => camera.lensDirection == CameraLensDirection.back,
      );
      final controller = CameraController(
        back.isNotEmpty ? back.first : cameras.first,
        ResolutionPreset.low,
        enableAudio: false,
      );
      opening = controller;
      await controller.initialize();
      if (!mounted || generation != _cameraGeneration) return;
      await controller.startImageStream((image) {
        if (mounted && identical(_controller, controller)) _analyzeFrame(image);
      });
      if (!mounted || generation != _cameraGeneration) return;
      _frameClock
        ..reset()
        ..start();
      _controller = controller;
      opening = null;
    } on Exception catch (error) {
      if (mounted && generation == _cameraGeneration) {
        _error = 'カメラを開始できません: $error';
      }
    } finally {
      if (opening != null) await _releaseCamera(opening);
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<void> _shutdownCamera() async {
    _cameraGeneration++;
    final controller = _controller;
    if (controller == null) return;
    _frameClock.stop();
    setState(() {
      _controller = null;
      _stopping = true;
      _detector.finish();
    });
    await _releaseCamera(controller);
    if (mounted) setState(() => _stopping = false);
  }

  Future<void> _releaseCamera(CameraController controller) async {
    try {
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
    } on CameraException {
      // Still dispose the controller if the stream has already closed.
    }
    try {
      await controller.dispose();
    } on Exception {
      // Initialization can fail or the platform may have released the camera.
    }
  }

  void _analyzeFrame(CameraImage image) {
    final now = _frameClock.elapsed;
    final contrast = CameraLightMeter.measure(image);
    if (contrast == null) return;
    final previous = (
      _detector.ready,
      _detector.signalOn,
      _detector.symbols,
      _detector.decoded,
    );
    _detector.addSample(contrast, now);
    if (previous !=
        (
          _detector.ready,
          _detector.signalOn,
          _detector.symbols,
          _detector.decoded,
        )) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final controller = _controller;
    _controller = null;
    if (controller != null) unawaited(_releaseCamera(controller));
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
                  color: _detector.signalOn
                      ? Theme.of(context).colorScheme.primary
                      : const Color(0xFFD5DADA),
                  width: _detector.signalOn ? 2 : 1,
                ),
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SelectableText(
                      _detector.decoded.isEmpty ? '—' : _detector.decoded,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    if (_detector.symbols.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        _detector.symbols,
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
          if (_receiving)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_detector.ready ? '受信中' : '明るさを調整中…'),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                  ),
                  onPressed: _starting || _stopping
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
