import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'game_icon.dart';
import 'game_rules_button.dart';
import 'glass_icon_button.dart';
import 'level_picker.dart';
import 'levels.dart';
import 'ocean_board.dart';
import 'puzzle.dart';
import 'progress_storage.dart';
import 'rules_sheet.dart';
import 'start_screen.dart';
import 'tutorial_progress.dart';
import 'tutorial_lesson.dart';
import 'victory_panel.dart';

void main() => runApp(const JellyfishFriends());

class JellyfishFriends extends StatelessWidget {
  const JellyfishFriends({super.key, this.home});

  final Widget? home;

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xff246b64),
      primary: const Color(0xff246b64),
      surface: const Color(0xfff1faf0),
      onSurface: const Color(0xff183e46),
    );
    const hoverLight = Color(0x20ffffff);
    const pressLight = Color(0x34ffffff);
    final buttonFeedback = ButtonStyle(
      overlayColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) return Colors.transparent;
        if (states.contains(WidgetState.pressed)) return pressLight;
        if (states.contains(WidgetState.hovered)) return hoverLight;
        if (states.contains(WidgetState.focused)) {
          return scheme.primary.withValues(alpha: .20);
        }
        return Colors.transparent;
      }),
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
        hoverColor: hoverLight,
        highlightColor: pressLight,
        splashFactory: NoSplash.splashFactory,
        iconButtonTheme: IconButtonThemeData(style: buttonFeedback),
        textButtonTheme: TextButtonThemeData(style: buttonFeedback),
      ),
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
                          GameIcon(GameSymbol.portrait, size: 38),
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
      home: home ?? const _GameSession(),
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
  final _visited = <int>[];
  bool _tutorialSeen = tutorialWasSeen();
  bool _loading = true;
  Future<void> _writes = Future.value();

  @override
  void initState() {
    super.initState();
    _restoreProgress();
  }

  Future<void> _restoreProgress() async {
    final saved = await loadProgress();
    if (saved != null) {
      try {
        final data = jsonDecode(saved);
        if (data is Map && data['version'] == 1) {
          _tutorialSeen = _tutorialSeen || data['tutorialSeen'] == true;
          final games = data['games'];
          if (games is List) {
            for (var i = 0; i < min(games.length, _games.length); i++) {
              final restored = Game.restore(levels[i], games[i]);
              if (restored != null) _games[i] = restored;
            }
          }
          final visited = data['visited'];
          if (visited is List) {
            for (final value in visited) {
              if (value is int && value >= 0 && value < _games.length) {
                _visited.remove(value);
                _visited.add(value);
              }
            }
          }
        }
      } catch (_) {
        // A damaged or unsupported save leaves the game playable.
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  void _saveProgress() {
    final value = jsonEncode({
      'version': 1,
      'tutorialSeen': _tutorialSeen,
      'visited': _visited,
      'games': [for (final game in _games) game.savedActions],
    });
    _writes = _writes.then((_) => saveProgress(value));
  }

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
          initialLevel: level,
          onLevelOpened: _rememberLevel,
          onChanged: _saveProgress,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  void _rememberLevel(int level) {
    _visited.remove(level);
    _visited.add(level);
    _saveProgress();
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
      MaterialPageRoute(
        builder: (context) => TutorialLesson(
          onDone: () => Navigator.of(context).pop(true),
          doneLabel: firstPlay ? 'К уровню 1' : 'Готово',
        ),
      ),
    );
    if (!mounted || seen != true) return;
    setState(() => _tutorialSeen = true);
    saveTutorialSeen();
    _saveProgress();
    if (firstPlay) await _play(0);
  }

  Future<void> _showRules() async {
    final practice = await showRulesSheet(context, offerTutorial: true);
    if (mounted && practice == true) await _openTutorial(firstPlay: false);
  }

  Future<void> _chooseField() async {
    final level = await pickField(context, games: _games);
    if (mounted && level != null) await _play(level);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading)
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final resumeLevel = _resumeLevel;
    final targetLevel =
        resumeLevel ?? max(0, _games.indexWhere((game) => !game.hasWon));
    return StartScreen(
      pack: LevelPack.forLevel(targetLevel),
      resumeTitle: resumeLevel == null
          ? null
          : _games[resumeLevel].puzzle.title,
      onPlay: () =>
          resumeLevel == null ? _start(targetLevel) : _play(targetLevel),
      onChooseField: _tutorialSeen ? _chooseField : null,
      onRules: _showRules,
    );
  }
}

enum _PartyAction { home, restart }

class _GameScreen extends StatefulWidget {
  const _GameScreen({
    required this.games,
    required this.initialLevel,
    required this.onLevelOpened,
    required this.onChanged,
  });

  final List<Game> games;
  final int initialLevel;
  final ValueChanged<int> onLevelOpened;
  final VoidCallback onChanged;

  @override
  State<_GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<_GameScreen> {
  static const _partyButtonSize = 65.0;
  static const _partyFooterHeight = _partyButtonSize + 16;

  late int _level = widget.initialLevel;
  int? _selected;
  String? _message;
  int _undoTurns = 0;
  bool _animateVictory = false;
  BridgeStrand? _pendingVictory;

  Game get _game => widget.games[_level];
  LevelPack get _pack => LevelPack.forLevel(_level);
  bool get _reduceMotion =>
      MediaQuery.disableAnimationsOf(context) ||
      MediaQuery.reduceMotionOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_reduceMotion) _pendingVictory = null;
    precacheImage(VictoryPanel.windowArtwork, context);
    _prepareShell();
  }

  void _prepareShell() {
    for (final progress in [LevelProgress.closed, LevelProgress.open]) {
      precacheImage(AssetImage(_pack.shellAsset(progress)), context);
    }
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
      if (result == BridgeResult.allowed) {
        widget.onChanged();
        _selected = null;
        _animateVictory = _game.won;
        _pendingVictory = _animateVictory && !_reduceMotion
            ? _game.lastConnection
            : null;
      } else if (_game.freeTentacles(index) > 0) {
        _selected = index;
        _message = null;
        return;
      }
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

  void _revealVictory(BridgeStrand strand) {
    if (!identical(_pendingVictory, strand)) return;
    setState(() => _pendingVictory = null);
  }

  void _removeBridge(Bridge bridge) {
    setState(() {
      _game.remove(bridge);
      widget.onChanged();
      _selected = null;
      _message = null;
    });
  }

  void _undo() {
    if (!_game.canUndo) return;
    setState(() {
      _game.undo();
      widget.onChanged();
      _undoTurns++;
      _selected = null;
      _message = null;
    });
  }

  void _reset() {
    setState(() {
      _game.reset();
      widget.onChanged();
      _selected = null;
      _message = 'Поле очищено. Сброс можно отменить.';
      _animateVictory = false;
      _pendingVictory = null;
    });
  }

  void _openLevel(int level) {
    widget.onLevelOpened(level);
    setState(() {
      _level = level;
      _selected = null;
      _message = null;
      _undoTurns = 0;
      _animateVictory = false;
      _pendingVictory = null;
    });
    _prepareShell();
  }

  Future<void> _showMenu() async {
    final action = await showDialog<_PartyAction>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
        constraints: const BoxConstraints(maxWidth: 320),
        child: _PausePanel(canRestart: _game.bridgeCount > 0),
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
    final showVictory = won && _pendingVictory == null;
    final pack = _pack;
    final colors = Theme.of(context).colorScheme;
    const insets = EdgeInsets.only(top: 12, bottom: 8);

    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): _cancel},
      child: Scaffold(
        body: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surface,
            image: DecorationImage(
              image: AssetImage(pack.backgroundAsset(_level)),
              fit: BoxFit.cover,
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              SafeArea(
                minimum: insets,
                child: Padding(
                  padding: const EdgeInsets.only(
                    top: GameRulesButton.size,
                    bottom: _partyFooterHeight,
                  ),
                  child: ExcludeSemantics(
                    excluding: won,
                    child: ExcludeFocus(
                      excluding: won,
                      child: IgnorePointer(
                        ignoring: won,
                        child: _buildBoard(context, won),
                      ),
                    ),
                  ),
                ),
              ),
              if (showVictory) const ColoredBox(color: Color(0x5410383b)),
              SafeArea(
                minimum: insets,
                child: Column(
                  children: [
                    if (!won) const GameRulesButton(),
                    Expanded(
                      child: showVictory
                          ? VictoryPanel(
                              key: ObjectKey(_game),
                              pack: pack,
                              animate: _animateVictory,
                              onNext: _level + 1 < widget.games.length
                                  ? () => _openLevel(_level + 1)
                                  : null,
                            )
                          : const SizedBox.shrink(),
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 620),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                        child: SizedBox(
                          height: _partyButtonSize,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              if (showVictory) ...[
                                GlassIconButton(
                                  size: _partyButtonSize,
                                  onPressed: _reset,
                                  label: 'Начать заново',
                                  icon: const GameIcon(
                                    GameSymbol.restart,
                                    size: 31,
                                  ),
                                ),
                                GlassIconButton(
                                  size: _partyButtonSize,
                                  onPressed: () => Navigator.of(context).pop(),
                                  label: 'На главную',
                                  icon: const GameIcon(
                                    GameSymbol.home,
                                    size: 31,
                                  ),
                                ),
                              ] else ...[
                                GlassIconButton(
                                  size: _partyButtonSize,
                                  onPressed: !won && _game.canUndo
                                      ? _undo
                                      : null,
                                  label: 'Отменить ход',
                                  icon: _UndoIcon(turn: _undoTurns),
                                ),
                                GlassIconButton(
                                  size: _partyButtonSize,
                                  onPressed: won ? null : _showMenu,
                                  label: 'Меню партии',
                                  icon: const GameIcon(
                                    GameSymbol.pause,
                                    size: 31,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBoard(BuildContext context, bool won) {
    final separated = _game.completeJellyfish == _game.puzzle.jellyfish.length;
    final status = won
        ? null
        : _message ??
              (separated
                  ? 'Получилось несколько компаний. Освободи щупальца и соедини группы.'
                  : null);
    final surface = Theme.of(context).colorScheme.surface;

    return LayoutBuilder(
      builder: (context, viewport) {
        final boardWidth = (viewport.maxWidth - 12).clamp(0.0, 620.0);
        final statusHeight = (viewport.maxHeight - 370).clamp(40.0, 92.0);
        const boardPadding = 8.0;
        const topClearance = GameRulesButton.boardClearance - boardPadding;
        final boardHeight = max(
          140.0 + topClearance,
          viewport.maxHeight - statusHeight - 2 * boardPadding,
        );
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: boardPadding),
            child: SizedBox(
              width: boardWidth,
              child: Column(
                children: [
                  SizedBox(
                    height: boardHeight,
                    child: OceanBoard(
                      game: _game,
                      backdrop: _pack.backdrop,
                      selected: _selected,
                      framed: false,
                      topClearance: topClearance,
                      onJellyfish: _tapJellyfish,
                      onBridge: _removeBridge,
                      onBackground: _cancel,
                      onVictoryFinished: _revealVictory,
                    ),
                  ),
                  SizedBox(
                    height: statusHeight,
                    child: status == null
                        ? null
                        : SingleChildScrollView(
                            child: Center(
                              child: Semantics(
                                liveRegion: true,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: surface,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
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
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PausePanel extends StatelessWidget {
  const _PausePanel({required this.canRestart});

  final bool canRestart;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1297 / 1212,
    child: DecoratedBox(
      decoration: const BoxDecoration(
        image: DecorationImage(
          image: AssetImage('assets/controls/pause-glass.webp'),
          fit: BoxFit.contain,
          colorFilter: ColorFilter.mode(Color(0xffc3f0e3), BlendMode.modulate),
        ),
      ),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 20),
          child: LayoutBuilder(
            builder: (_, bounds) {
              final size = max(0.0, (bounds.maxWidth - 12) / 3);
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Semantics(
                    header: true,
                    child: const Text(
                      'Пауза',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Color(0xff193f41),
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      GlassIconButton(
                        size: size,
                        icon: GameIcon(GameSymbol.play, size: size * .46),
                        label: 'Вернуться к игре',
                        onPressed: () => Navigator.pop(context),
                      ),
                      GlassIconButton(
                        size: size,
                        icon: GameIcon(GameSymbol.home, size: size * .46),
                        label: 'На главную',
                        onPressed: () =>
                            Navigator.pop(context, _PartyAction.home),
                      ),
                      GlassIconButton(
                        size: size,
                        icon: GameIcon(GameSymbol.restart, size: size * .46),
                        label: 'Начать заново',
                        onPressed: canRestart
                            ? () => Navigator.pop(context, _PartyAction.restart)
                            : null,
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}

class _UndoIcon extends StatelessWidget {
  const _UndoIcon({required this.turn});

  final int turn;

  @override
  Widget build(BuildContext context) {
    const icon = GameIcon(GameSymbol.undo, size: 31);
    if (turn == 0 ||
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.reduceMotionOf(context)) {
      return icon;
    }
    return TweenAnimationBuilder<double>(
      key: ValueKey(turn),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 370),
      child: icon,
      builder: (context, progress, child) => Transform.rotate(
        angle: -.95 * progress * (1 - progress),
        child: child,
      ),
    );
  }
}
