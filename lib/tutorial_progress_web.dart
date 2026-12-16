import 'package:web/web.dart' as web;

const _key = bool.fromEnvironment('NEW_RULES')
    ? 'jellyfish-friends.new-rules.tutorial-seen'
    : 'jellyfish-friends.tutorial-seen';

bool tutorialWasSeen() {
  try {
    return web.window.localStorage.getItem(_key) == '1';
  } catch (_) {
    return false;
  }
}

void saveTutorialSeen() {
  try {
    web.window.localStorage.setItem(_key, '1');
  } catch (_) {
    // The game session still remembers the choice when storage is unavailable.
  }
}
