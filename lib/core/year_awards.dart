/// "Yılın Enleri": one winner per category of each year, settled by the
/// server on 1 January (server/leaderboard/src/awards.js). The app shows
/// them; winners keep the medal, and winning the same one again changes its
/// colour ([AwardTier]).
library;

import 'package:flutter/material.dart';

import 'mascot_look.dart';
import 'number_format.dart';

/// The categories; [id] is the server's `kind`, the order the announcement's.
enum AwardKind {
  gladiator('gladiator', 'Yılın Gladyatörü', 'En çok düello kazanan'),
  wolf('wolf', 'Yılın Kurdu', 'Günün sorularında en çok birinci olan'),
  sniper('sniper', 'Yılın Keskin Nişancısı', 'En yüksek isabet oranı'),
  strategist(
    'strategist',
    'Yılın Stratejisti',
    'Düelloda en yüksek kazanma oranı',
  ),
  mathematician(
    'mathematician',
    'Yılın Matematikçisi',
    'En çok matematik düellosu kazanan',
  ),
  record('record', 'Yılın Rekortmeni', 'Bir günde en yüksek puan'),
  treasurer(
    'treasurer',
    'Yılın Hazinedarı',
    'Günün sorularında en çok puan toplayan',
  ),
  marathon(
    'marathon',
    'Yılın Maratoncusu',
    'Günün sorularını en çok gün oynayan',
  );

  const AwardKind(this.id, this.title, this.description);

  final String id;
  final String title;

  /// What it is given for.
  final String description;

  static AwardKind? parse(Object? id) {
    for (final k in values) {
      if (k.id == id) return k;
    }
    return null;
  }

  /// The winner's number in words.
  String result(int value) {
    final n = formatNumber(value);
    return switch (this) {
      gladiator => '$n galibiyet',
      wolf => '$n birincilik',
      sniper => '%$n isabet',
      strategist => '%$n galibiyet',
      mathematician => '$n galibiyet',
      record || treasurer => '$n puan',
      marathon => '$n gün',
    };
  }
}

/// A medal's metal: the more often the same award was won, the rarer.
enum AwardTier {
  gold(
    'Altın',
    Color(0xFFFFEDB0),
    Color(0xFFF2B92B),
    Color(0xFF9A6400),
    Color(0xFF5B3A00),
  ),
  emerald(
    'Zümrüt',
    Color(0xFFB9FBD9),
    Color(0xFF17B877),
    Color(0xFF04694A),
    Color(0xFF033D2E),
  ),
  ruby(
    'Yakut',
    Color(0xFFFFC2CE),
    Color(0xFFE8315B),
    Color(0xFF8E0F35),
    Color(0xFF4E0420),
  ),
  diamond(
    'Elmas',
    Color(0xFFF2FDFF),
    Color(0xFF6CCBFF),
    Color(0xFF5B4BE0),
    Color(0xFF231A75),
  );

  const AwardTier(this.label, this.light, this.mid, this.dark, this.deep);

  final String label;

  /// Shine, body and shadow of the rim, and the field behind the symbol.
  final Color light;
  final Color mid;
  final Color dark;
  final Color deep;

  /// The tier of an award won [times] times.
  static AwardTier of(int times) => values[times.clamp(1, values.length) - 1];
}

/// One category's winner in a year.
@immutable
class AwardWinner {
  const AwardWinner({
    required this.kind,
    required this.nickname,
    required this.value,
    this.times = 1,
    this.look = MascotLook.philosopher,
    this.isMe = false,
  });

  static AwardWinner? fromJson(Object? json) {
    if (json is! Map) return null;
    final kind = AwardKind.parse(json['kind']);
    final nickname = json['nickname'], value = json['value'];
    final times = json['times'], look = json['look'];
    if (kind == null || nickname is! String || value is! int) return null;
    return AwardWinner(
      kind: kind,
      nickname: nickname,
      value: value,
      times: times is int ? times : 1,
      look: MascotLook.parse(look is String ? look : null),
      isMe: json['me'] == true,
    );
  }

  final AwardKind kind;
  final String nickname;
  final int value;

  /// How often the player had won this award by that year.
  final int times;
  final MascotLook look;
  final bool isMe;
}

/// The years in which the player won [kind], oldest first.
@immutable
class OwnAward {
  const OwnAward(this.kind, this.years);

  final AwardKind kind;
  final List<int> years;

  AwardTier get tier => AwardTier.of(years.length);

  /// The server's `mine` rows by category. Unknown kinds (from a newer
  /// server) are skipped.
  static List<OwnAward> listFrom(Object? json) {
    final years = <AwardKind, List<int>>{};
    for (final row in json is List ? json : const []) {
      if (row is! Map) continue;
      final kind = AwardKind.parse(row['kind']), year = row['year'];
      if (kind != null && year is int) (years[kind] ??= []).add(year);
    }
    return [
      for (final kind in AwardKind.values)
        if (years[kind] case final list?) OwnAward(kind, list..sort()),
    ];
  }
}

/// A year's winners as the server sends them.
@immutable
class YearAwards {
  const YearAwards({
    required this.year,
    required this.years,
    required this.winners,
  });

  static YearAwards? fromJson(Object? json) {
    if (json is! Map) return null;
    final year = json['year'], years = json['years'], winners = json['winners'];
    if (years is! List || winners is! List || (year != null && year is! int)) {
      return null;
    }
    final list = [for (final w in winners) ?AwardWinner.fromJson(w)]
      ..sort((a, b) => a.kind.index - b.kind.index);
    return YearAwards(
      year: year as int?,
      years: [
        for (final y in years)
          if (y is int) y,
      ],
      winners: list,
    );
  }

  /// Null before the first year is settled.
  final int? year;

  /// Every year with winners, newest first.
  final List<int> years;
  final List<AwardWinner> winners;
}

/// The year whose winners are announced at [now], in Turkey time like the
/// server: the one that just ended, in January and February.
int? announcedYear(DateTime now) {
  final t = now.toUtc().add(const Duration(hours: 3));
  return t.month <= 2 ? t.year - 1 : null;
}
