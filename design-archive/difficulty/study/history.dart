import 'dart:convert';
import 'dart:math';

import 'package:jellyfish_friends/puzzle.dart';

import '../boards.dart';
import '../pilot.dart';
import '../portrait_boards.dart';
import '../wide_boards.dart';
import '../zoom_boards.dart';

typedef Json = Map<String, dynamic>;
const wideStudy = bool.fromEnvironment('WIDE_STUDY');
const portraitStudy = bool.fromEnvironment('PORTRAIT_STUDY');
const zoomStudy = bool.fromEnvironment('ZOOM_STUDY');
const usesForm2 = wideStudy || portraitStudy || zoomStudy;
bool zoomEnabled(int index) => zoomStudy && index >= 2;
const catalog = zoomStudy
    ? zoomBoards
    : portraitStudy
    ? portraitBoards
    : wideStudy
    ? wideBoards
    : pilotBoards;
const version = zoomStudy
    ? zoomVersion
    : portraitStudy
    ? portraitVersion
    : wideStudy
    ? wideVersion
    : pilotVersion;
const storageKey = 'jellyfish-friends.study.$version.v1';
const versions = {
  'format': 1,
  'study': '5x50',
  'catalog': version,
  'build': zoomStudy
      ? 'pilot-web-4'
      : portraitStudy
      ? 'pilot-web-3'
      : wideStudy
      ? 'pilot-web-2'
      : 'pilot-web-1',
  'rules': 'classic-1',
  'form': usesForm2 ? 2 : 1,
};
const question = 'Почему начала заново?';
const answers = [
  'Запуталась',
  'Хотела попробовать другой путь',
  'Проще начать сначала',
  'Отвлеклась или проверяла игру',
  'Случайно',
  'Другое',
];
const interests = ['Скорее нет', 'Да', 'Очень'];
const moves = {'connect', 'remove', 'undo', 'reset'};
const overlays = {
  'results',
  'form',
  'guide',
  'rules',
  'question',
  'pause',
  'hidden',
  'rotated',
};
final ids = catalog.keys.toList(growable: false);

/// A reader chooses the expected catalog, never the file being imported.
class HistoryCatalog {
  HistoryCatalog({
    required this.header,
    required this.grids,
    required this.metadata,
    this.zoomFrom,
    this.invitation,
  });
  final Json header;
  final Map<String, String> grids;
  final Json Function(String id) metadata;
  final List<QuestionCue> Function(History)? invitation;
  final int? zoomFrom;
  bool canZoom(int index) => zoomFrom != null && index >= zoomFrom!;
  late final keys = List<String>.unmodifiable(grids.keys);
  late final indices = Map<String, int>.unmodifiable({
    for (final (i, id) in keys.indexed) id: i,
  });
  bool get byId => header['format'] != 1;
  bool get hasReview => header['form'] != 1;
  String get key =>
      'jellyfish-friends.study.${header['catalog']}.v${header['format']}';
}

final pilotHistoryCatalog = HistoryCatalog(
  header: versions,
  grids: catalog,
  metadata: (_) => const {'theme': 'sandy-cove-02'},
  zoomFrom: zoomStudy ? 2 : null,
);

String token() {
  final random = Random.secure();
  return List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

void check(bool ok) {
  if (!ok) throw const FormatException('Не удалось проверить историю');
}

// Detect accidental edits and truncation. This is not an authenticity check.
String stamp(Object value) {
  var hash = 0;
  for (final c in jsonEncode(value).codeUnits) {
    hash = (hash * 31 + c) & 0x7fffffff;
  }
  return hash.toRadixString(16);
}

bool same(Object? a, Object? b) => jsonEncode(a) == jsonEncode(b);

class Frame {
  Frame(this.kind, this.actions, this.at);
  final String kind;
  final List<List<Object>> actions;
  final int at;
}

typedef QuestionCue = ({String code, String basis, int options});

class Attempt {
  Attempt(this.board, this.number, HistoryCatalog source)
    : multi = source.invitation != null,
      id = '${source.keys[board]}/$number',
      game = Game(parseBoard(source.grids[source.keys[board]]!, board + 1));
  final int board, number;
  final Game game;
  final String id;
  final undo = <int>[];
  final frames = <Frame>[Frame('start', [], 0)];
  int active = 0;
  bool skipped = false;
  final bool multi;
  final _shown = <String, QuestionCue>{};
  final _responses = <String, int?>{};
  Map<String, int?> get responses => Map.unmodifiable(_responses);
  bool questionsSkipped = false;
  bool asked = false;
  bool reviewed = false;
  String get dimensions {
    final fish = game.puzzle.jellyfish;
    return '${fish.map((j) => j.column).toSet().length} столбцов · ${fish.map((j) => j.row).toSet().length} рядов';
  }

  int? get resetSeq {
    final actions = game.savedActions;
    final i = actions.lastIndexWhere((e) => e.first == 'reset');
    return i < 0 ? null : undo[i];
  }

  int? score, interest, answer;
  String note = '';
  bool get separated =>
      !game.won && game.completeJellyfish == game.puzzle.jellyfish.length;
  int get longest {
    var best = 0;
    for (var i = 1; i < frames.length; i++) {
      if (gap(i) > gap(best)) best = i;
    }
    return best;
  }

  int gap(int i) => i == 0 ? 0 : frames[i].at - frames[i - 1].at;
  Game replay(int i) => Game.restore(game.puzzle, frames[i].actions)!;

  Json snapshot() => {
    'attempt': id,
    'actions': game.savedActions,
    'undo': undo,
    'won': game.won,
    'skipped': skipped,
    'activeMs': active,
    'score': score,
    'interest': interest,
    'note': note,
    if (multi) ...{
      'reviewed': reviewed,
      'questionsSkipped': questionsSkipped,
      'questions': [
        for (final q in _shown.values)
          {'code': q.code, 'basis': q.basis, 'answer': _responses[q.code]},
      ],
    } else ...{
      'asked': asked,
      'answer': answer,
    },
  };

  Json move(String kind, List args, int seq) {
    check(!game.won);
    final data = <String, dynamic>{};
    if (kind == 'connect' || kind == 'remove') {
      check(args.length == 2);
      final int a = args[0], b = args[1];
      final edge = bridgeBetween(a, b);
      final before = game.bridges[edge] ?? 0;
      if (kind == 'connect') {
        check(game.connect(a, b) == BridgeResult.allowed);
      } else {
        check(before > 0);
        game.remove(edge);
      }
      data.addAll({
        'before': before,
        'after': game.bridges[edge] ?? 0,
        'input': kind == 'connect' ? 'pair' : 'bridge',
      });
    } else {
      check(args.isEmpty);
      if (kind == 'undo') {
        check(game.canUndo);
        data['source'] = undo.removeLast();
        game.undo();
      } else {
        check(kind == 'reset' && game.bridges.isNotEmpty);
        game.reset();
      }
    }
    if (kind != 'undo') undo.add(seq);
    skipped = false;
    frames.add(Frame(kind, game.savedActions, active));
    return {
      ...data,
      'outcome': game.won
          ? 'win'
          : separated
          ? 'separate'
          : 'playing',
      'state': stamp([game.savedActions, undo]),
    };
  }
}

class History {
  History({String? history, HistoryCatalog? source})
    : history = history ?? token(),
      source = source ?? pilotHistoryCatalog;
  final HistoryCatalog source;
  final String history;
  final events = <Json>[];
  final attempts = <Attempt>[];
  final paused = <String>{};
  final sessions = <String>{};
  int index = 0;
  int elapsed = 0;
  bool ready = false;
  String? session;
  final _latest = <int, Attempt>{};
  final _byAttempt = <String, List<Json>>{};
  Attempt? latest(int i) => _latest[i];
  Iterable<Json> eventsFor(Attempt a) => _byAttempt[a.id] ?? const [];
  Attempt get current => latest(index)!;
  int get solved =>
      attempts.where((a) => a.game.won).map((a) => a.board).toSet().length;
  int get deferred => _latest.values.where((a) => a.skipped).length;
  bool get running => ready && paused.isEmpty && !current.game.won;

  List<QuestionCue> get pendingQuestions =>
      source.invitation?.call(this) ?? const [];

  Json _questions(String kind, List args) {
    final a = current;
    check(a.game.won && a.reviewed && paused.contains('question'));
    if (kind == 'ask') {
      final batch = pendingQuestions;
      check(args.isEmpty && !a.asked && batch.isNotEmpty && batch.length <= 3);
      check(batch.map((q) => q.code).toSet().length == batch.length);
      for (final q in batch) {
        a._shown[q.code] = q;
        a._responses[q.code] = null;
      }
      a.asked = true;
      return {
        'questions': [
          for (final q in batch) {'code': q.code, 'basis': q.basis},
        ],
      };
    }
    check(a.asked);
    if (kind == 'skipQuestions') {
      check(
        args.isEmpty &&
            !a.questionsSkipped &&
            a._responses.values.every((v) => v == null),
      );
      a.questionsSkipped = true;
      return {};
    }
    check(args.length == 2 && args.first is String);
    final q = a._shown[args.first];
    final value = args.last;
    check(
      q != null &&
          (value == null || (value is int && value >= 0 && value < q.options)),
    );
    a._responses[q!.code] = value;
    return {'basis': q.basis};
  }

  // Live events and imported events go through the same transition function.
  void apply(String sid, int ms, String utc, String kind, List args) {
    final seq = events.length + 1;
    final extra = <String, dynamic>{};
    final fresh = sid != session;
    if (fresh) {
      check(
        kind == 'open' &&
            sessions.add(sid) &&
            RegExp(r'^[0-9a-f]{32}$').hasMatch(sid),
      );
      extra['unknownTail'] = session != null && running;
      paused.clear();
      ready = false;
      session = sid;
      elapsed = 0;
    }
    check(
      ms >= elapsed &&
          utc.endsWith('Z') &&
          DateTime.parse(utc).toIso8601String() == utc,
    );
    if (running) current.active += ms - elapsed;
    elapsed = ms;
    if (kind == 'open' || kind == 'again') {
      check(args.length == 1);
      final next = source.byId ? source.indices[args.first] : args.first;
      if (next is! int || next < 0 || next >= source.keys.length) {
        throw const FormatException('Неизвестная задача');
      }
      final previous = latest(next);
      if (kind == 'again') check(next == index && previous?.game.won == true);
      if (!fresh) extra['left'] = current.id;
      index = next;
      if (previous == null || kind == 'again') {
        final attempt = Attempt(index, (previous?.number ?? 0) + 1, source);
        attempts.add(attempt);
        _latest[index] = attempt;
        extra['mode'] = previous == null ? 'new' : 'again';
      } else {
        extra['mode'] = previous.game.won ? 'review' : 'resume';
        if (!fresh) previous.skipped = false;
      }
      ready = false;
    } else if (kind == 'layout') {
      check(args.length == 2 && args[0] is bool && args[1] is Map);
      final Map sizes = args[1];
      check(
        sizes.length == 8 &&
            [
              'width',
              'height',
              'fieldWidth',
              'fieldHeight',
              'target',
              'digit',
              'bridgeWidth',
              'bridgeLength',
            ].every(
              (k) => sizes[k] is num && sizes[k] >= 0 && sizes[k] <= 100000,
            ),
      );
      extra['orientation'] = sizes['width'] > sizes['height']
          ? 'landscape'
          : 'portrait';
      if (args.first) {
        paused.add('rotated');
      } else {
        paused.remove('rotated');
      }
      ready = true;
    } else if (kind == 'overlay') {
      check(
        args.length == 2 && overlays.contains(args.first) && args.last is bool,
      );
      final String name = args.first;
      check(args.last ? paused.add(name) : paused.remove(name));
    } else if (kind == 'view') {
      check(running && source.canZoom(index) && args.length == 2);
      check(const {'pinch', 'pan', 'fit'}.contains(args.first));
      check(args.last is int && args.last >= 100 && args.last <= 200);
      if (args.first == 'fit') check(args.last == 100);
    } else if (moves.contains(kind)) {
      check(running);
      extra.addAll(current.move(kind, args, seq));
    } else if (kind == 'reject') {
      check(
        running &&
            args.length == 2 &&
            args.every(
              (i) =>
                  i is int &&
                  i >= 0 &&
                  i < current.game.puzzle.jellyfish.length,
            ),
      );
      final result = current.game.canConnect(args.first, args.last);
      check(result != BridgeResult.allowed);
      extra['reason'] = result.name;
    } else if (kind == 'skip') {
      check(!current.game.won && args.isEmpty);
      current.skipped = true;
    } else if (kind == 'feedback') {
      check(args.length == 3 && paused.contains('form'));
      final int? score = args[0], interest = args[1];
      check(score == null || (score >= 1 && score <= 5));
      check(interest == null || (interest >= 0 && interest < interests.length));
      check(args[2] is String);
      current.score = score;
      current.interest = interest;
      current.note = args[2];
      if (current.game.won) current.reviewed = true;
    } else if (kind == 'skipReview') {
      check(
        source.hasReview &&
            current.game.won &&
            paused.contains('form') &&
            args.isEmpty,
      );
      current.reviewed = true;
    } else if (source.invitation != null &&
        const {'ask', 'answer', 'skipQuestions'}.contains(kind)) {
      extra.addAll(_questions(kind, args));
    } else if (kind == 'ask' || kind == 'answer') {
      check(current.game.won && paused.contains('question'));
      if (source.hasReview) {
        final seq = current.resetSeq;
        check(seq != null && current.reviewed);
        extra.addAll({'question': 'reset-1', 'basis': events[seq! - 1]['id']});
      } else {
        // Read the original export format without asking its retired question.
        extra.addAll({'question': 'touch-1', 'basis': source.keys[index]});
      }
      if (kind == 'ask') {
        check(args.isEmpty && !current.asked);
        current.asked = true;
      } else {
        check(args.length == 1 && current.asked);
        final int? value = args.single;
        check(
          value == null ||
              (value >= 0 && value < (source.hasReview ? answers.length : 5)),
        );
        current.answer = value;
      }
    } else {
      throw const FormatException('Неизвестное действие');
    }
    events.add({
      'seq': seq,
      'id': '$sid/$seq',
      'session': sid,
      'ms': ms,
      'utc': utc,
      'board': source.keys[index],
      'attempt': current.id,
      'kind': kind,
      'args': args,
      'activeMs': current.active,
      'won': current.game.won,
      ...extra,
    });
    (_byAttempt[current.id] ??= []).add(events.last);
  }

  Json data() => {
    ...source.header,
    'history': history,
    'boards': [
      for (final (i, id) in source.keys.indexed)
        if (latest(i) != null)
          {
            'id': id,
            'number': i + 1,
            ...source.metadata(id),
            'grid': source.grids[id],
            'fingerprint': stamp(source.grids[id]!),
          },
    ],
    'events': events,
    'current': current.id,
    'attempts': [for (final a in attempts) a.snapshot()],
  };

  // Derived only when exporting. The journal remains the source of truth.
  Json summary(Attempt a) {
    final entries = eventsFor(a);
    int count(String kind) => entries.where((e) => e['kind'] == kind).length;
    final ratings = entries
        .where((e) => e['kind'] == 'feedback')
        .map((e) => e['args'][0])
        .whereType<int>();
    final minimum =
        a.game.puzzle.jellyfish.fold<int>(0, (sum, j) => sum + j.tentacles) ~/
        2;
    return {
      'attempt': a.id,
      'firstScore': ratings.firstOrNull,
      'lastScore': a.score,
      'minimum': minimum,
      'added': count('connect'),
      'removed': count('remove'),
      'undos': count('undo'),
      'resets': count('reset'),
      if (source.zoomFrom != null) 'viewChanges': count('view'),
      if (source.hasReview)
        'sinceResetMs': a.resetSeq == null
            ? null
            : a.active - (events[a.resetSeq! - 1]['activeMs'] as int),
      'separate': entries.where((e) => e['outcome'] == 'separate').length,
      'returns': entries.where((e) => e['mode'] == 'resume').length,
      'firstLineMs': a.frames.length > 1 ? a.frames[1].at : null,
      'longestGapMs': a.frames.length > 1 ? a.gap(a.longest) : null,
    };
  }

  String encode({String? exportId, String? exported}) {
    final body = {
      ...data(),
      if (exportId != null) ...{
        'exportId': exportId,
        'exported': exported,
        'summary': attempts.map(summary).toList(),
      },
    };
    return jsonEncode({...body, 'checksum': stamp(body)});
  }

  static History decode(
    String raw, {
    bool file = false,
    HistoryCatalog? source,
  }) {
    final expected = source ?? pilotHistoryCatalog;
    final Json body = jsonDecode(raw);
    final digest = body.remove('checksum');
    check(digest == stamp(body));
    if (file) {
      check(RegExp(r'^[0-9a-f]{32}$').hasMatch(body.remove('exportId')));
      final String date = body.remove('exported');
      check(
        date.endsWith('Z') && DateTime.parse(date).toIso8601String() == date,
      );
    }
    for (final e in expected.header.entries) {
      check(body[e.key] == e.value);
    }
    check(RegExp(r'^[0-9a-f]{32}$').hasMatch(body['history']));
    final result = History(history: body['history'], source: expected);
    final List events = body['events'];
    check(events.isNotEmpty);
    for (final e in events) {
      result.apply(e['session'], e['ms'], e['utc'], e['kind'], e['args']);
      check(same(result.events.last, e));
    }
    if (file) {
      check(
        same(
          result.attempts.map(result.summary).toList(),
          body.remove('summary'),
        ),
      );
    }
    check(same(result.data(), body));
    return result;
  }

  // Reject divergent histories and older copies. Opening a menu, reloading
  // and generating a file do not constitute new player input.
  bool canReplaceWith(History other) {
    check(same(source.header, other.source.header));
    if (history != other.history) return true;
    final n = min(events.length, other.events.length);
    for (var i = 0; i < n; i++) {
      if (!same(events[i], other.events[i]))
        throw const FormatException('Конфликт записей');
    }
    if (events.length <= n) return other.events.length > n;
    const changes = {
      ...moves,
      'feedback',
      'skipReview',
      'skipQuestions',
      'answer',
      'ask',
      'skip',
      'again',
    };
    if (events.skip(n).any((e) => changes.contains(e['kind']))) {
      throw const FormatException('Более ранняя копия');
    }
    return false;
  }
}
