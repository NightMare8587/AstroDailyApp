import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const dhruvVoiceChannel = MethodChannel('astrodaily/voice');

enum VoiceListenOutcome { listening, denied, unavailable, error }

enum VoiceSpeakOutcome { speaking, unavailable, error }

/// On-device speech-to-text and text-to-speech for Dhruv. No audio is stored or sent to our server.
abstract class DhruvVoice {
  Future<VoiceListenOutcome> startListening({
    required String lang,
    required void Function(String text, bool isFinal) onResult,
    required void Function(String status) onStatus,
  });

  Future<void> stopListening();

  Future<void> cancelListening();

  Future<VoiceSpeakOutcome> speak(
    String text, {
    required String lang,
    required String id,
    required void Function(String id) onDone,
  });

  Future<void> stopSpeaking();

  void dispose();
}

class MethodChannelDhruvVoice implements DhruvVoice {
  MethodChannelDhruvVoice([this._channel = dhruvVoiceChannel]);

  final MethodChannel _channel;
  void Function(String text, bool isFinal)? _onResult;
  void Function(String status)? _onStatus;
  void Function(String id)? _onSpeakDone;
  bool _handlerInstalled = false;
  int _listenSession = 0;

  void _ensureHandler() {
    if (_handlerInstalled) return;
    _handlerInstalled = true;
    _channel.setMethodCallHandler((call) async {
      final args = call.arguments as Map?;
      switch (call.method) {
        case 'speechResult':
          final text = args?['text'] as String? ?? '';
          final isFinal = args?['final'] as bool? ?? false;
          _onResult?.call(text, isFinal);
        case 'speechStatus':
          final status = args?['status'] as String? ?? 'error';
          _onStatus?.call(status);
        case 'speakDone':
          final id = args?['id'] as String? ?? '';
          _onSpeakDone?.call(id);
      }
    });
  }

  String _locale(String lang) => lang == 'hi' ? 'hi-IN' : 'en-IN';

  @override
  Future<VoiceListenOutcome> startListening({
    required String lang,
    required void Function(String text, bool isFinal) onResult,
    required void Function(String status) onStatus,
  }) async {
    _ensureHandler();
    final session = ++_listenSession;
    _onResult = (text, isFinal) {
      if (session == _listenSession) onResult(text, isFinal);
    };
    _onStatus = (status) {
      if (session == _listenSession) onStatus(status);
    };
    try {
      final res = await _channel.invokeMethod<String>('startListening', {
        'locale': _locale(lang),
      });
      return switch (res) {
        'listening' => VoiceListenOutcome.listening,
        'denied' => VoiceListenOutcome.denied,
        'unavailable' => VoiceListenOutcome.unavailable,
        _ => VoiceListenOutcome.error,
      };
    } catch (_) {
      return VoiceListenOutcome.unavailable;
    }
  }

  @override
  Future<void> stopListening() async {
    try {
      await _channel.invokeMethod<void>('stopListening');
    } catch (_) {}
  }

  @override
  Future<void> cancelListening() async {
    _listenSession++;
    _onResult = null;
    _onStatus = null;
    try {
      await _channel.invokeMethod<void>('cancelListening');
    } catch (_) {}
  }

  @override
  Future<VoiceSpeakOutcome> speak(
    String text, {
    required String lang,
    required String id,
    required void Function(String id) onDone,
  }) async {
    _ensureHandler();
    _onSpeakDone = onDone;
    try {
      final res = await _channel.invokeMethod<String>('speak', {
        'text': text,
        'locale': _locale(lang),
        'id': id,
      });
      return switch (res) {
        'speaking' => VoiceSpeakOutcome.speaking,
        'unavailable' => VoiceSpeakOutcome.unavailable,
        _ => VoiceSpeakOutcome.error,
      };
    } catch (_) {
      return VoiceSpeakOutcome.unavailable;
    }
  }

  @override
  Future<void> stopSpeaking() async {
    try {
      await _channel.invokeMethod<void>('stopSpeaking');
    } catch (_) {}
  }

  @override
  void dispose() {
    _listenSession++;
    _onResult = null;
    _onStatus = null;
    _onSpeakDone = null;
    if (_handlerInstalled) {
      _channel.setMethodCallHandler(null);
      _handlerInstalled = false;
    }
  }
}

final dhruvVoiceProvider = Provider<DhruvVoice?>(
  (ref) => (!kIsWeb && Platform.isAndroid) ? MethodChannelDhruvVoice() : null,
);
