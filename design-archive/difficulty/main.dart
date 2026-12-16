import 'package:jellyfish_friends/main.dart' show JellyfishFriends;
import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import 'trial.dart';

void main() {
  final trio = Uri.base.queryParameters['set'] == 'trio';
  final key = 'jellyfish-friends.trial.v1.${trio ? "trio" : "sample"}';
  String? saved;
  try {
    saved = web.window.localStorage.getItem(key);
  } catch (_) {
    // The session still works without persistent storage.
  }
  runApp(
    JellyfishFriends(
      home: Trial(
        trio: trio,
        saved: saved,
        save: (value) => web.window.localStorage.setItem(key, value),
      ),
    ),
  );
}
