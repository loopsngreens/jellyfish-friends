import 'package:web/web.dart' as web;

const _key = 'jellyfish-friends.progress.v1';
Future<String?> loadProgress() async {
  try {
    return web.window.localStorage.getItem(_key);
  } catch (_) {
    return null;
  }
}

Future<void> saveProgress(String value) async {
  try {
    web.window.localStorage.setItem(_key, value);
  } catch (_) {}
}
