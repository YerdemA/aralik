import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/scoring.dart';
import 'question.dart';

/// Where a question was answered.
enum AnswerMode { daily, free, math, duel, tournament, ramadan, past }

/// Answers kept on the phone, newest last.
const int answerHistoryLimit = 500;

/// One locked answer, as kept for "Cevapların". A bank question is kept by
/// its id only, so a corrected answer shows corrected; a generated one
/// (distances, math) carries its text and answer.
@immutable
class HistoryEntry {
  const HistoryEntry({
    required this.questionId,
    required this.mode,
    required this.at,
    required this.points,
    required this.hit,
    this.guess,
    this.low,
    this.high,
    this.generated,
  });

  factory HistoryEntry.of(
    Question q, {
    required AnswerMode mode,
    required DateTime at,
    required int points,
    int? guess,
    int? low,
    int? high,
  }) => HistoryEntry(
    questionId: q.id,
    mode: mode,
    at: at,
    points: points,
    hit: low != null && isHit(low, high!, q.answer),
    guess: guess,
    low: low,
    high: high,
    generated: isGenerated(q.id) ? q : null,
  );

  /// Generated ids are `dist:…` and `math:…`, Ramazan's sets `ram:…`; the
  /// bank's are `q0001`.
  static bool isGenerated(String id) => id.contains(':');

  final String questionId;
  final AnswerMode mode;
  final DateTime at;
  final int points;
  final bool hit;

  /// Null when time ran out before a guess.
  final int? guess;
  final int? low;
  final int? high;

  /// The whole question, when it is not in the bank.
  final Question? generated;

  /// The question, from [bank] unless generated; null when the bank does
  /// not have it.
  Question? question(Map<String, Question> bank) =>
      generated ?? bank[questionId];

  String encode() => jsonEncode({
    'q': questionId,
    'm': mode.name,
    't': at.millisecondsSinceEpoch,
    'p': points,
    if (hit) 'h': 1,
    if (low != null) 'r': [guess, low, high],
    if (generated case final q?) 'g': _encodeQuestion(q),
  });

  /// Null for an entry this version cannot read.
  static HistoryEntry? decode(String source) {
    try {
      final json = jsonDecode(source) as Map<String, dynamic>;
      final range = json['r'] as List?;
      final generated = json['g'] as Map<String, dynamic>?;
      return HistoryEntry(
        questionId: json['q'] as String,
        mode: AnswerMode.values.byName(json['m'] as String),
        at: DateTime.fromMillisecondsSinceEpoch(json['t'] as int),
        points: json['p'] as int,
        hit: json['h'] == 1,
        guess: range?[0] as int?,
        low: range?[1] as int?,
        high: range?[2] as int?,
        generated: generated == null ? null : Question.fromJson(generated),
      );
    } on Object {
      return null;
    }
  }

  static Map<String, Object?> _encodeQuestion(Question q) => {
    'id': q.id,
    'text': q.text,
    'answer': q.answer,
    'unit': q.unit,
    'kind': q.kind.name,
    'category': q.category.jsonValue,
    'source': q.source,
    'data_year': q.dataYear,
    'fun_fact': ?q.funFact,
  };
}
