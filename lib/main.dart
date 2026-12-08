import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'levels.dart';
import 'ocean_board.dart';
import 'puzzle.dart';
import 'start_screen.dart';
import 'tutorial_screen.dart';
import 'tutorial_progress.dart';

const _ink = Color(0xffedf8ff);
const _muted = Color(0xffadc6d9);
const _mint = Color(0xff94f0dc);
const _panel = Color(0xff132a3e);

void main() => runApp(const JellyfishFriends());

class JellyfishFriends extends StatelessWidget {
  const JellyfishFriends({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: _mint,
      brightness: Brightness.dark,
      primary: _mint,
      surface: _panel,
      onSurface: _ink,
    );
    return MaterialApp(
      title: 'Jellyfish Friends',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        fontFamily: 'Nunito',
        colorScheme: scheme,
        scaffoldBackgroundColor: const Color(0xff091a2b),
      ),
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
          onRules: _showRules,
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
    final practice = await _showRulesDialog(context);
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

class _GameScreen extends StatefulWidget {
  const _GameScreen({
    required this.games,
    required this.backdrops,
    required this.faces,
    required this.initialLevel,
    required this.onLevelOpened,
    required this.onRules,
  });

  final List<Game> games;
  final List<OceanBackdrop> backdrops;
  final List<List<JellyFace>> faces;
  final int initialLevel;
  final ValueChanged<int> onLevelOpened;
  final VoidCallback onRules;

  @override
  State<_GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<_GameScreen> {
  final _scrollController = ScrollController();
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

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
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
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
  }

  Future<void> _chooseField() async {
    final level = await pickField(
      context,
      games: widget.games,
      backdrops: widget.backdrops,
      currentLevel: _level,
    );
    if (mounted && level != null) _openLevel(level);
  }

  @override
  Widget build(BuildContext context) {
    final total = _game.puzzle.jellyfish.length;
    final complete = _game.completeJellyfish;
    final won = _game.won;
    final status =
        _message ??
        (won
            ? 'Все медузы держатся за руки.'
            : complete == total
            ? 'Получилось несколько компаний. Соедини всех в одну.'
            : _selected != null
            ? 'Теперь нажми на соседнюю медузу.'
            : 'Нажми на медузу, чтобы вытянуть щупальце.');
    final board = OceanBoard(
      game: _game,
      backdrop: widget.backdrops[_level % widget.backdrops.length],
      faces: widget.faces[_level],
      selected: _selected,
      onJellyfish: _tapJellyfish,
      onBridge: _removeBridge,
      onBackground: _cancel,
    );
    final actions = Wrap(
      spacing: 10,
      runSpacing: 8,
      children: [
        OutlinedButton.icon(
          onPressed: _game.canUndo ? _undo : null,
          icon: const Icon(Icons.undo_rounded, size: 19),
          label: const Text('Отменить'),
        ),
        OutlinedButton.icon(
          onPressed: _game.bridgeCount > 0 ? _reset : null,
          icon: const Icon(Icons.replay_rounded, size: 19),
          label: const Text('Сначала'),
        ),
      ],
    );

    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): _cancel},
      child: Scaffold(
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(-.68, -.72),
              radius: 1.12,
              colors: [Color(0xff163647), Color(0xff091a2b)],
            ),
          ),
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 860;
                final compact = constraints.maxWidth < 470;
                return SingleChildScrollView(
                  controller: _scrollController,
                  padding: EdgeInsets.fromLTRB(
                    compact ? 14 : 28,
                    compact ? 15 : 26,
                    compact ? 14 : 28,
                    28,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1136),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _Header(
                            compact: compact,
                            onHome: () => Navigator.of(context).pop(),
                            onRules: widget.onRules,
                          ),
                          SizedBox(height: compact ? 16 : 26),
                          if (wide)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      _LevelTitle(title: _game.puzzle.title),
                                      const SizedBox(height: 14),
                                      board,
                                      const SizedBox(height: 14),
                                      actions,
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 22),
                                SizedBox(
                                  width: 302,
                                  child: _sidebar(complete, total, status, won),
                                ),
                              ],
                            )
                          else ...[
                            _LevelTitle(title: _game.puzzle.title),
                            const SizedBox(height: 9),
                            Semantics(
                              liveRegion: true,
                              child: Text(
                                won
                                    ? 'Дружная компания собрана! $status'
                                    : status,
                                style: const TextStyle(
                                  color: _mint,
                                  height: 1.35,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            board,
                            const SizedBox(height: 12),
                            actions,
                            const SizedBox(height: 16),
                            _sidebar(complete, total, null, won),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _sidebar(int complete, int total, String? status, bool won) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _panel,
        border: Border.all(color: const Color(0xff29475b)),
        borderRadius: BorderRadius.circular(26),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 39,
                  height: 39,
                  decoration: const BoxDecoration(
                    color: Color(0xff204753),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    won ? Icons.celebration_rounded : Icons.favorite_rounded,
                    color: _mint,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    won ? 'Компания собрана!' : 'Дружная компания',
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 17),
            Semantics(
              label: 'Медуз без свободных щупалец',
              value: '$complete из $total',
              excludeSemantics: true,
              child: Text(
                '$complete из $total медуз готовы',
                style: const TextStyle(color: _muted, fontSize: 14),
              ),
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: complete / total,
              minHeight: 7,
              borderRadius: BorderRadius.circular(99),
              backgroundColor: const Color(0xff29465a),
              color: _mint,
            ),
            if (status != null) ...[
              const SizedBox(height: 15),
              Semantics(
                liveRegion: true,
                child: Text(
                  status,
                  style: const TextStyle(
                    color: _ink,
                    height: 1.4,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 18),
            if (won && _level + 1 < widget.games.length) ...[
              FilledButton.icon(
                onPressed: () => _openLevel(_level + 1),
                icon: const Icon(Icons.arrow_forward_rounded),
                label: const Text('Следующее поле'),
              ),
              const SizedBox(height: 14),
            ],
            OutlinedButton.icon(
              onPressed: _chooseField,
              icon: const Icon(Icons.map_outlined, size: 19),
              label: const Text('Выбрать поле'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.compact,
    required this.onHome,
    required this.onRules,
  });

  final bool compact;
  final VoidCallback onHome;
  final VoidCallback onRules;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton.outlined(
          onPressed: onHome,
          tooltip: 'На главную',
          icon: const Icon(Icons.home_outlined),
        ),
        SizedBox(width: compact ? 9 : 14),
        Expanded(
          child: Text(
            'Jellyfish Friends',
            style: TextStyle(
              fontSize: compact ? 24 : 36,
              height: 1.1,
              fontWeight: FontWeight.w800,
              letterSpacing: compact ? -.7 : -1.2,
            ),
          ),
        ),
        if (compact)
          IconButton.outlined(
            onPressed: onRules,
            tooltip: 'Правила',
            icon: const Icon(Icons.help_outline_rounded),
          )
        else
          OutlinedButton.icon(
            onPressed: onRules,
            icon: const Icon(Icons.help_outline_rounded, size: 19),
            label: const Text('Правила'),
          ),
      ],
    );
  }
}

class _LevelTitle extends StatelessWidget {
  const _LevelTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 27,
        fontWeight: FontWeight.w700,
        letterSpacing: -.5,
        height: 1.2,
      ),
    );
  }
}

Future<bool?> _showRulesDialog(BuildContext context) {
  return showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Как играть'),
      content: const SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Собери всех медуз в одну компанию. Число на куполе показывает, сколько щупалец должно быть соединено у каждой.',
            ),
            SizedBox(height: 14),
            Text(
              'Нажми на медузу, затем на ближайшую к ней по горизонтали или вертикали. Повторное нажатие на ту же медузу втянет щупальце.',
            ),
            SizedBox(height: 14),
            Text(
              'У каждой пары может быть до двух соединений. Щупальца не пересекаются и не проходят через других медуз.',
            ),
            SizedBox(height: 14),
            Text(
              'Чтобы убрать одно соединение, нажми на него. Кнопка «Отменить» возвращает предыдущий ход.',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Закрыть'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Пройти обучение'),
        ),
      ],
    ),
  );
}
