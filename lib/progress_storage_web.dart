import 'package:web/web.dart' as web;

const _key = bool.fromEnvironment('NEW_RULES')
    ? 'jellyfish-friends.new-rules.progress.v1'
    : 'jellyfish-friends.progress.v1';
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
