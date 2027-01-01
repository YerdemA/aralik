import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:aralik/core/progress.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Progress merge(Progress moved, Progress own, {int today = 100}) =>
      mergeProgress(moved: moved, own: own, today: today);

  test('every stored key is either carried or named as staying', () {
    // Literals of the files that write to shared_preferences. A new key
    // must be placed in core/progress.dart, or the backup would forget it.
    final literal = RegExp(
      r"(?:Key|Prefix|_\w+)\s*=\s*'([a-z][a-z0-9_]+)'|"
      r"_?prefs\??\s*\.\s*(?:set|get)\w+\(\s*'([a-z][a-z0-9_]+)\$?",
    );
    final missing = <String>{};
    var seen = 0;
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      final source = file.readAsStringSync();
      if (!source.contains('SharedPreferences')) continue;
      for (final m in literal.allMatches(source)) {
        final key = (m.group(1) ?? m.group(2))!;
        seen++;
        if (!isCarried(key) &&
            !isCarried('${key}5') &&
            !stayingKeys.contains(key)) {
          missing.add('$key (${file.path})');
        }
      }
    }
    expect(seen, greaterThan(50));
    expect(missing, isEmpty);
    expect(stayingKeys.where(isCarried), isEmpty);
  });

  test('packing keeps everything, and only what is carried', () {
    final progress = <String, Object>{
      'seen_ids': ['a', 'ğ'],
      'answered': 12,
      'sound_on': false,
      'daily_results_5': ['80:1', '-10:0'],
      'daily_started_5': '123',
      'past_results_4': ['80:1'],
    };
    final back = unpackProgress(packProgress({...progress, 'lb_token': 'x'}))!;
    expect(back.progress, progress);
    expect(back.damaged, isFalse);
  });

  test('a damaged backup gives what can be read', () {
    String pack(Object json) =>
        base64Encode(gzip.encode(utf8.encode(jsonEncode(json))));
    final part = unpackProgress(
      pack({
        'answered': 'many',
        'hits': 3,
        'daily_results_5': ['oops'],
        'completed_days': ['1', 'x'],
        'from_the_future': 1,
      }),
    )!;
    expect(part.progress, {
      'hits': 3,
      'completed_days': ['1'],
    });
    expect(part.damaged, isTrue);
    expect(unpackProgress('not a backup'), isNull);
    expect(unpackProgress(pack([1])), isNull);
  });

  test('a huge history still fits the server', () {
    final random = Random(1);
    final packed = packProgress({
      'answered': 60000,
      'answer_log': [
        for (var i = 0; i < 60000; i++)
          '${random.nextInt(1 << 30)}:${random.nextInt(1 << 30)}',
      ],
    });
    expect(packed.length, lessThanOrEqualTo(maxPackedLength));
    expect(unpackProgress(packed)!.progress['answered'], 60000);
  });

  test('two progresses join without counting anything twice', () {
    final joined = merge(
      {
        'completed_days': ['1', '2'],
        'badges': ['a'],
        'answered': 50,
        'hits': 20,
        'theme_mode': 'dark',
        'mascot_changed_at': 10,
      },
      {
        'completed_days': ['2', '3', '400'],
        'badges': ['a', 'b'],
        'answered': 10,
        'hits': 9,
        'theme_mode': 'light',
        'mascot_changed_at': 20,
        'ramadan_kadir': true,
      },
    );
    expect(joined, {
      'completed_days': ['1', '2', '3'], // 400 is a wrong clock
      'badges': ['a', 'b'],
      'answered': 50, // together with its own hits
      'hits': 20,
      'theme_mode': 'dark',
      'mascot_changed_at': 20,
      'ramadan_kadir': true,
    });
    expect(merge(joined, joined), joined, reason: 'safe to repeat');
  });

  test('a day played on both keeps the fuller answers and never reopens', () {
    final joined = merge(
      {
        'daily_results_5': ['10:1'],
        'lb_answers_5': 'one',
        'past_results_3': ['10:1', '20:1'],
      },
      {
        'daily_results_5': ['50:1', '60:1'],
        'daily_started_5': '9',
        'lb_answers_5': 'two',
        'past_results_3': ['90:1', '90:1'],
      },
    );
    expect(joined['daily_results_5'], ['50:1', '60:1']);
    expect(joined['daily_started_5'], '9');
    expect(joined['lb_answers_5'], 'two');
    expect(joined['past_results_3'], ['10:1', '20:1']);
  });

  test('codes are read as people type them', () {
    expect(normalizeTransferCode(' k7pm-3xqd r9tb '), 'K7PM3XQDR9TB');
    expect(normalizeTransferCode('K7PM–3XQD–R9TB'), 'K7PM3XQDR9TB');
    expect(normalizeTransferCode('K7PM3XQDR9T'), isNull);
    expect(normalizeTransferCode('K7PM3XQDR9T0'), isNull);
    expect(normalizeTransferCode('K7PM3XQDR9Tİ'), isNull);
    expect(showTransferCode('K7PM3XQDR9TB'), 'K7PM-3XQD-R9TB');
  });
}
