import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'levels.dart';
import 'ocean_board.dart';
import 'puzzle.dart';
import 'rules_slides.dart';
import 'start_screen.dart';
import 'tutorial_progress.dart';
import 'tutorial_screen.dart';

void main() => runApp(const JellyfishFriends());

class JellyfishFriends extends StatelessWidget {
  const JellyfishFriends({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xff246b64),
      primary: const Color(0xff246b64),
      surface: const Color(0xfff1faf0),
      onSurface: const Color(0xff183e46),
    );
    return MaterialApp(
      title: 'Jellyfish Friends',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(fontFamily: 'Nunito', colorScheme: scheme),
      builder: (context, child) {
        final mobile =
            defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS;
        final rotated =
            mobile &&
            MediaQuery.orientationOf(context) == Orientation.landscape;
        return Stack(
          fit: StackFit.expand,
          children: [
            Offstage(
              offstage: rotated,
              child: ExcludeFocus(
                excluding: rotated,
                child: TickerMode(enabled: !rotated, child: child!),
              ),
            ),
            if (rotated)
              const Scaffold(
                body: SafeArea(
                  child: Center(
                    child: Padding(
                      padding: EdgeInsets.all(18),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.stay_current_portrait_rounded, size: 38),
                          SizedBox(height: 10),
                          Text(
                            'Поверни телефон вертикально, чтобы продолжить',
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
      home: const _GameSession(),
    );
  }
}

class _GameSession extends StatefulWidget {
  const _GameSession();

  @override
  State<_GameSession> createState() => _GameSessionState();
}

class _GameSessionState extends State<_GameSession> {
  final _games = levels.map(Game.new).toList();
  final _random = Random();
  late final _backdrops = OceanBackdrop.values.toList()..shuffle(_random);
  late final _faces = [
    for (final level in levels)
      List.generate(
        level.jellyfish.length,
        (_) => _random.nextBool() ? JellyFace.boy : JellyFace.girl,
      ),
  ];
  final _visited = <int>[];
  bool _tutorialSeen = tutorialWasSeen();

  int? get _resumeLevel {
    for (final level in _visited.reversed) {
      final game = _games[level];
      if (game.canUndo && !game.won) return level;
    }
    return null;
  }

  Future<void> _play(int level) async {
    _rememberLevel(level);
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => _GameScreen(
          games: _games,
          backdrops: _backdrops,
          faces: _faces,
          initialLevel: level,
          onLevelOpened: _rememberLevel,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  void _rememberLevel(int level) {
    _visited.remove(level);
    _visited.add(level);
  }

  Future<void> _start(int level) async {
    if (_tutorialSeen) {
      await _play(level);
    } else {
      await _openTutorial(firstPlay: true);
    }
  }

  Future<void> _openTutorial({required bool firstPlay}) async {
    final seen = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => TutorialScreen(firstPlay: firstPlay)),
    );
    if (!mounted || seen != true) return;
    _tutorialSeen = true;
    saveTutorialSeen();
    if (firstPlay) await _play(0);
  }

  Future<void> _showRules() async {
    final practice = await showRulesSlides(context);
    if (mounted && practice == true) await _openTutorial(firstPlay: false);
  }

  Future<void> _chooseField() async {
    final level = await pickField(
      context,
      games: _games,
      backdrops: _backdrops,
    );
    if (mounted && level != null) await _play(level);
  }

  @override
  Widget build(BuildContext context) {
    final resumeLevel = _resumeLevel;
    final firstUnsolved = _games.indexWhere((game) => !game.won);
    return StartScreen(
      resumeTitle: resumeLevel == null
          ? null
          : _games[resumeLevel].puzzle.title,
      onPlay: () => resumeLevel == null
          ? _start(firstUnsolved < 0 ? 0 : firstUnsolved)
          : _play(resumeLevel),
      onChooseField: _chooseField,
      onRules: _showRules,
    );
  }
}

enum _PartyAction { home, restart }

class _GameScreen extends StatefulWidget {
  const _GameScreen({
    required this.games,
    required this.backdrops,
    required this.faces,
    required this.initialLevel,
    required this.onLevelOpened,
  });

  final List<Game> games;
  final List<OceanBackdrop> backdrops;
  final List<List<JellyFace>> faces;
  final int initialLevel;
  final ValueChanged<int> onLevelOpened;

  @override
  State<_GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<_GameScreen> {
  late int _level = widget.initialLevel;
  int? _selected;
  String? _message;

  Game get _game => widget.games[_level];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) precacheJellyFaces(context);
    });
  }

  void _cancel() {
    if (_selected == null && _message == null) return;
    setState(() {
      _selected = null;
      _message = null;
    });
  }

  void _tapJellyfish(int index) {
    final from = _selected;
    if (from == index) {
      _cancel();
      return;
    }
    setState(() {
      if (from == null) {
        if (_game.freeTentacles(index) > 0) {
          _selected = index;
          _message = null;
        } else {
          _message = 'Эта медуза уже заняла все щупальца. Нажми на связь, чтобы убрать её.';
        }
        return;
      }
      final result = _game.connect(from, index);
      if (result == BridgeResult.allowed) _selected = null;
      _message = switch (result) {
        BridgeResult.allowed => null,
        BridgeResult.notNeighbors =>
          'Выбери ближайшую медузу в том же ряду или столбце.',
        BridgeResult.doubleBridge => 'У этой пары уже два соединения.',
        BridgeResult.noFreeTentacle => 'У этой медузы уже заняты все щупальца.',
        BridgeResult.crossesBridge =>
          'На пути уже есть связь. Щупальца не пересекаются.',
      };
    });
  }

  void _removeBridge(Bridge bridge) {
    setState(() {
      _game.remove(bridge);
      _selected = null;
      _message = null;
    });
  }

  void _undo() {
    setState(() {
      _game.undo();
      _selected = null;
      _message = null;
    });
  }

  void _reset() {
    setState(() {
      _game.reset();
      _selected = null;
      _message = 'Поле очищено. Сброс можно отменить.';
    });
  }

  void _openLevel(int level) {
    widget.onLevelOpened(level);
    setState(() {
      _level = level;
      _selected = null;
      _message = null;
    });
  }

  Future<void> _showMenu() async {
    final action = await showModalBottomSheet<_PartyAction>(
      context: context,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 460),
      showDragHandle: true,
      builder: (context) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.home_outlined),
                title: const Text('На главную'),
                onTap: () => Navigator.pop(context, _PartyAction.home),
              ),
              ListTile(
                leading: const Icon(Icons.replay_rounded),
                title: const Text('Начать заново'),
                enabled: _game.bridgeCount > 0,
                onTap: () => Navigator.pop(context, _PartyAction.restart),
              ),
              ListTile(
                leading: const Icon(Icons.close_rounded),
                title: const Text('Вернуться к игре'),
                onTap: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    switch (action) {
      case _PartyAction.home:
        Navigator.of(context).pop();
      case _PartyAction.restart:
        _reset();
      case null:
        return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final won = _game.won;
    final separated =
        !won && _game.completeJellyfish == _game.puzzle.jellyfish.length;
    final status = won
        ? 'Компания собрана!'
        : _message ??
              (separated
                  ? 'Получилось несколько компаний. Освободи щупальца и соедини группы.'
                  : null);
    final backdrop = widget.backdrops[_level % widget.backdrops.length];
    final colors = Theme.of(context).colorScheme;

    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): _cancel},
      child: Scaffold(
        body: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surface,
            image: DecorationImage(image: backdrop.image, fit: BoxFit.cover),
          ),
          child: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, viewport) {
                      final innerWidth = max(0.0, viewport.maxWidth - 12);
                      final maxBoardWidth = min(
                        620.0,
                        max(
                          180.0,
                          (viewport.maxHeight - 112) * OceanBoard.ratio,
                        ),
                      );
                      final boardWidth = min(innerWidth, maxBoardWidth);
                      return Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: SizedBox(
                            width: boardWidth,
                            child: Column(
                              children: [
                                OceanBoard(
                                  game: _game,
                                  backdrop: backdrop,
                                  faces: widget.faces[_level],
                                  selected: _selected,
                                  framed: false,
                                  onJellyfish: _tapJellyfish,
                                  onBridge: _removeBridge,
                                  onBackground: _cancel,
                                ),
                                SizedBox(
                                  height: 92,
                                  child: SingleChildScrollView(
                                    child: Column(
                                      children: [
                                        if (status != null)
                                          Semantics(
                                            liveRegion: true,
                                            child: DecoratedBox(
                                              decoration: BoxDecoration(
                                                color: colors.surface,
                                                borderRadius:
                                                    BorderRadius.circular(16),
                                              ),
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 12,
                                                      vertical: 7,
                                                    ),
                                                child: Text(
                                                  status,
                                                  textAlign: TextAlign.center,
                                                ),
                                              ),
                                            ),
                                          ),
                                        if (won &&
                                            _level + 1 < widget.games.length)
                                          FilledButton(
                                            onPressed: () =>
                                                _openLevel(_level + 1),
                                            child: const Text(
                                              'Следующий уровень',
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 620),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton.filledTonal(
                          onPressed: _game.canUndo ? _undo : null,
                          tooltip: 'Отменить ход',
                          icon: const Icon(Icons.undo_rounded),
                        ),
                        IconButton.filledTonal(
                          onPressed: _showMenu,
                          tooltip: 'Меню партии',
                          icon: const Icon(Icons.menu_rounded),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
