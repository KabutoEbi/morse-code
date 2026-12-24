import 'dart:math' as math;

import 'morse_codec.dart';

class MorseLightDetector {
  MorseLightDetector({required this.unit});

  final Duration unit;
  static const _turnOnContrast = .04;
  static const _turnOffContrast = .02;

  List<double> _baseline = [];
  Duration? _calibrationStartedAt;
  Duration? _lastSampleAt;
  Duration? _candidateAt;
  Duration? _candidateSeenAt;
  Duration? _pulseStartedAt;
  Duration? _pulseEndedAt;
  bool _wordGap = false;
  String _symbols = '';
  String _decoded = '';

  bool get ready => _calibrationStartedAt == null && _baseline.isNotEmpty;
  bool get signalOn => _pulseStartedAt != null;
  String get symbols => _symbols;
  String get decoded => _decoded;

  void addSample(List<double> contrast, Duration now) {
    final previous = _lastSampleAt;
    if (previous == null || now - previous > unit * .75) {
      _reset();
      _baseline = List.of(contrast);
      _calibrationStartedAt = now;
      _lastSampleAt = now;
      return;
    }
    if (now <= previous) return;
    _lastSampleAt = now;

    final interval = now - previous;
    final calibrationStartedAt = _calibrationStartedAt;
    if (calibrationStartedAt != null) {
      _updateBaseline(contrast, interval, unit ~/ 4);
      if (now - calibrationStartedAt >= unit * 2) _calibrationStartedAt = null;
      return;
    }

    var increase = 0.0;
    for (var i = 0; i < contrast.length; i++) {
      increase = math.max(increase, contrast[i] - _baseline[i]);
    }
    final on = increase >= (signalOn ? _turnOffContrast : _turnOnContrast);
    if (on == signalOn) {
      _candidateAt = null;
      _candidateSeenAt = null;
      if (!on) {
        _updateBaseline(contrast, interval, unit * 2);
        _consumeSilence(now);
      } else if (now - _pulseStartedAt! > unit * 4.5) {
        _reset();
      }
      return;
    }

    // Confirm the edge using later samples, then date it between the frames
    // that bracketed the original crossing.
    final candidateAt = _candidateAt ??= previous + interval ~/ 2;
    final candidateSeenAt = _candidateSeenAt ??= now;
    if (now - candidateSeenAt < (on ? unit ~/ 8 : unit ~/ 5)) return;
    _candidateAt = null;
    _candidateSeenAt = null;

    if (on) {
      _consumeSilence(candidateAt);
      _pulseStartedAt = candidateAt;
      return;
    }

    final length = candidateAt - _pulseStartedAt!;
    _pulseStartedAt = null;
    if (length > unit * 4.5) {
      _reset();
    } else if (length >= unit ~/ 2) {
      _symbols += length < unit * 2 ? '.' : '-';
      _pulseEndedAt = candidateAt;
    }
  }

  void finish() {
    if (!signalOn && _candidateAt == null) _commitLetter();
    _reset();
  }

  void _updateBaseline(
    List<double> contrast,
    Duration interval,
    Duration smoothing,
  ) {
    final weight =
        interval.inMicroseconds / (smoothing + interval).inMicroseconds;
    for (var i = 0; i < contrast.length; i++) {
      _baseline[i] += (contrast[i] - _baseline[i]) * weight;
    }
  }

  void _consumeSilence(Duration now) {
    final endedAt = _pulseEndedAt;
    if (endedAt == null) return;
    final gap = now - endedAt;
    // Use the midpoints between the 1-, 3- and 7-unit gaps.
    if (gap >= unit * 2) _commitLetter();
    if (gap >= unit * 5) {
      _wordGap = true;
      _pulseEndedAt = null;
    }
  }

  void _commitLetter() {
    if (_symbols.isEmpty) return;
    if (_wordGap && _decoded.isNotEmpty) _decoded += ' ';
    _decoded += MorseCodec.decode(_symbols);
    _symbols = '';
    _wordGap = false;
  }

  void _reset() {
    _baseline = [];
    _calibrationStartedAt = null;
    _lastSampleAt = null;
    _candidateAt = null;
    _candidateSeenAt = null;
    _pulseStartedAt = null;
    _pulseEndedAt = null;
    _wordGap = _decoded.isNotEmpty;
    _symbols = '';
  }
}
