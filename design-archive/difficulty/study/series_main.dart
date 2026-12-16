import 'package:material_ui/material_ui.dart';
import 'package:jellyfish_friends/main.dart' show JellyfishFriends;

import 'main.dart' show BrowserPort;
import 'screen.dart';
import 'series_recorder.dart';
import 'series_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final db = await SeriesStore.open();
    final rec = SeriesRecorder(db, BrowserPort(key: db.log.source.key));
    await rec.settled;
    runApp(
      JellyfishFriends(home: StudyScreen(recorder: rec, startAtHome: true)),
    );
  } catch (_) {
    runApp(
      const JellyfishFriends(
        home: Scaffold(
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Не удалось открыть историю. Проверь доступ к хранилищу и перезагрузи страницу. Сохранённые данные не заменены.',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
