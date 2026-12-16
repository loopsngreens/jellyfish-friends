import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/widgets.dart';
import 'package:jellyfish_friends/main.dart' show JellyfishFriends;
import 'package:web/web.dart' as web;

import 'history.dart';
import 'recorder.dart';
import 'screen.dart';

void main() => runApp(
  JellyfishFriends(home: StudyScreen(recorder: Recorder(BrowserPort()))),
);

class BrowserPort implements StudyPort {
  BrowserPort({this.key = storageKey});
  final String key;
  @override
  String? read() => web.window.localStorage.getItem(key);

  @override
  void write(String? expected, String value) {
    if (read() != expected) throw StateError('Запись изменилась');
    web.window.localStorage.setItem(key, value);
  }

  @override
  void download(String name, String text) {
    final blob = web.Blob(
      [text.toJS].toJS,
      web.BlobPropertyBag(type: 'application/json;charset=utf-8'),
    );
    final url = web.URL.createObjectURL(blob);
    final link = web.HTMLAnchorElement()
      ..href = url
      ..download = name;
    web.document.body!.append(link);
    try {
      link.click();
    } finally {
      link.remove();
      Timer(const Duration(minutes: 1), () => web.URL.revokeObjectURL(url));
    }
  }

  @override
  Future<String?> pick() async {
    final input = web.HTMLInputElement()
      ..type = 'file'
      ..accept = '.json,application/json'
      ..hidden = true.toJS;
    web.document.body!.append(input);
    try {
      final done = Completer<void>();
      void finish(web.Event _) {
        if (!done.isCompleted) done.complete();
      }

      input.addEventListener('cancel', finish.toJS);
      input.addEventListener('change', finish.toJS);
      input.click();
      await done.future;
      final file = input.files?.item(0);
      if (file == null) return null;
      if (file.size > 10000000) throw const FormatException();
      return (await file.text().toDart).toDart;
    } finally {
      input.remove();
    }
  }
}
