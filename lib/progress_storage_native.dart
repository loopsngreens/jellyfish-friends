import 'package:flutter/services.dart';

const _channel = MethodChannel('jellyfish_friends/progress');
Future<String?> loadProgress() async {
  try {
    return await _channel.invokeMethod<String>('load');
  } catch (_) {
    return null;
  }
}

Future<void> saveProgress(String value) async {
  try {
    await _channel.invokeMethod<void>('save', value);
  } catch (_) {}
}
