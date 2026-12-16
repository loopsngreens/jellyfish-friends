import 'dart:io';

import 'history.dart';

/// Read one pilot export in place. Do not print notes, answers or identifiers.
void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('Usage: dart verify.dart <export.json>');
    exitCode = 64;
    return;
  }
  try {
    final file = File(args.single);
    check(file.lengthSync() <= 10000000);
    final original = History.decode(file.readAsStringSync(), file: true);
    final stored = original.encode();
    final copy = History.decode(stored);
    final counts = verifyReplays(copy);
    check(copy.encode() == stored);
    stdout.writeln(
      'Verified ${copy.events.length} events, ${copy.attempts.length} attempts, ${copy.solved} wins, ${counts.steps} replay steps.',
    );
  } catch (_) {
    stderr.writeln('Cannot validate this copy against the pilot catalog.');
    exitCode = 1;
  }
}

({int steps, int undos}) verifyReplays(History copy) {
  var steps = 0, undos = 0;
  for (final attempt in copy.attempts) {
    final events = copy
        .eventsFor(attempt)
        .where((e) => moves.contains(e['kind']))
        .toList();
    check(events.length + 1 == attempt.frames.length);
    final game = attempt.replay(events.length);
    check(game.won == attempt.game.won);
    check(same(game.savedActions, attempt.game.savedActions));
    // Restore each step, then undo the entire available stack and check
    // each return position against the corresponding recorded prefix.
    final undo = <int>[];
    final before = <int, Frame>{};
    for (final (i, frame) in attempt.frames.indexed) {
      final position = attempt.replay(i);
      check(same(position.savedActions, frame.actions));
      if (i == 0) {
        check(!position.canUndo);
        continue;
      }
      final event = events[i - 1];
      check(position.won == event['won'] && frame.at == event['activeMs']);
      check(frame.kind == event['kind']);
      if (event['kind'] == 'undo') {
        check(undo.removeLast() == event['source']);
      } else {
        undo.add(event['seq']);
        before[event['seq']] = attempt.frames[i - 1];
      }
      check(stamp([position.savedActions, undo]) == event['state']);
      steps++;
    }
    check(same(undo, attempt.undo));
    for (final seq in attempt.undo.reversed) {
      check(game.canUndo);
      game.undo();
      check(same(game.savedActions, before[seq]!.actions));
      undos++;
    }
    check(!game.canUndo);
  }
  return (steps: steps, undos: undos);
}
