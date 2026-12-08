import 'tutorial_progress_stub.dart'
    if (dart.library.js_interop) 'tutorial_progress_web.dart'
    as storage;

bool tutorialWasSeen() => storage.tutorialWasSeen();

void saveTutorialSeen() => storage.saveTutorialSeen();
