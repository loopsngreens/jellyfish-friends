import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'brush_icon.dart';
import 'button_feedback.dart';
import 'fullscreen_control.dart';
import 'game_rules_button.dart';
import 'level_picker.dart';
import 'levels.dart';
import 'ocean_board.dart';
import 'puzzle.dart';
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
        actionIconTheme: ActionIconThemeData(
          backButtonIconBuilder: (context) {
            final platform = Theme.of(context).platform;
            final cupertino =
                !kIsWeb &&
                (platform == TargetPlatform.iOS ||
                    platform == TargetPlatform.macOS);
            return BrushIcon(cupertino ? 'back-ios' : 'back');
          },
        ),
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
                          BrushIcon('portrait', size: 38),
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
    final resumeLevel = _resumeLevel;
    final firstUnsolved = _games.indexWhere((game) => !game.won);
    return StartScreen(
      resumeTitle: resumeLevel == null
          ? null
          : _games[resumeLevel].puzzle.title,
      onPlay: () => resumeLevel == null
          ? _start(firstUnsolved < 0 ? 0 : firstUnsolved)
          : _play(resumeLevel),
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
  });

  final List<Game> games;
  final int initialLevel;
  final ValueChanged<int> onLevelOpened;

  @override
  State<_GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<_GameScreen> {
  static const _partyFooterHeight = _PartyButton.height + 16;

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
      _selected = null;
      _message = null;
    });
  }

  void _undo() {
    if (!_game.canUndo) return;
    setState(() {
      _game.undo();
      _undoTurns++;
      _selected = null;
      _message = null;
    });
  }

  void _reset() {
    setState(() {
      _game.reset();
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
        constraints: const BoxConstraints.tightFor(width: 320),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            image: DecorationImage(
              image: AssetImage('assets/controls/pause-sand.webp'),
              fit: BoxFit.fill,
            ),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 46, 16, 50),
            child: Column(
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
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _PartyButton(
                      onPressed: () => Navigator.pop(context),
                      label: 'Вернуться к игре',
                      asset: 'assets/controls/stone-resume.webp',
                    ),
                    _PartyButton(
                      onPressed: () =>
                          Navigator.pop(context, _PartyAction.home),
                      label: 'На главную',
                      asset: _PartyButton.home,
                    ),
                    _PartyButton(
                      onPressed: _game.bridgeCount > 0
                          ? () => Navigator.pop(context, _PartyAction.restart)
                          : null,
                      label: 'Начать заново',
                      asset: _PartyButton.restart,
                    ),
                  ],
                ),
                const FullscreenControl(),
              ],
            ),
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
              image: pack.backdrop.image,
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
                          height: _PartyButton.height,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              if (showVictory) ...[
                                _PartyButton(
                                  onPressed: _reset,
                                  label: 'Начать заново',
                                  asset: _PartyButton.restart,
                                ),
                                _PartyButton(
                                  onPressed: () => Navigator.of(context).pop(),
                                  label: 'На главную',
                                  asset: _PartyButton.home,
                                ),
                              ] else ...[
                                _PartyButton(
                                  onPressed: !won && _game.canUndo
                                      ? _undo
                                      : null,
                                  label: 'Отменить ход',
                                  asset: 'assets/controls/nautilus-undo.webp',
                                  turn: _undoTurns,
                                ),
                                _PartyButton(
                                  onPressed: won ? null : _showMenu,
                                  label: 'Меню партии',
                                  asset: 'assets/controls/scallop-pause.webp',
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

class _PartyButton extends StatelessWidget {
  const _PartyButton({
    required this.onPressed,
    required this.label,
    required this.asset,
    this.turn = 0,
  });

  static const height = 65.0;
  static const home = 'assets/controls/stone-home.webp';
  static const restart = 'assets/controls/stone-restart.webp';

  final VoidCallback? onPressed;
  final String label;
  final String asset;
  final int turn;

  @override
  Widget build(BuildContext context) {
    final icon = Image.asset(
      asset,
      width: 71,
      height: height,
      excludeFromSemantics: true,
    );
    final animate =
        turn > 0 &&
        !MediaQuery.disableAnimationsOf(context) &&
        !MediaQuery.reduceMotionOf(context);
    return ButtonFeedback(
      builder: (states) => IconButton(
        statesController: states,
        onPressed: onPressed,
        style: IconButton.styleFrom(
          fixedSize: const Size(71, height),
          padding: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        icon: Semantics(
          label: label,
          child: Opacity(
            opacity: onPressed == null ? .5 : 1,
            child: animate
                ? TweenAnimationBuilder<double>(
                    key: ValueKey(turn),
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 370),
                    child: icon,
                    builder: (context, progress, child) => Transform.rotate(
                      angle: -.95 * progress * (1 - progress),
                      child: child,
                    ),
                  )
                : icon,
          ),
        ),
      ),
    );
  }
}
