// Local UI exercise only. Never write fixtures to a player database.
import 'package:flutter/widgets.dart';
import 'package:jellyfish_friends/main.dart' show JellyfishFriends;

import 'preview_catalog.dart';
import 'main.dart' show BrowserPort;
import 'recorder.dart';
import 'screen.dart';

void main() => runApp(
  JellyfishFriends(
    home: StudyScreen(
      recorder: Recorder(
        BrowserPort(key: previewCatalog.key),
        source: previewCatalog,
      ),
    ),
  ),
);
