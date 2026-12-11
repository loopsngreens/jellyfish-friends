import 'progress_storage_native.dart'
    if (dart.library.js_interop) 'progress_storage_web.dart'
    as storage;

Future<String?> loadProgress() => storage.loadProgress();
Future<void> saveProgress(String value) => storage.saveProgress(value);
