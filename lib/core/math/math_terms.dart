/// Terms a math question may use that not every player knows ("yarı
/// ömür", "bileşik faiz", "determinant", …), explained under the question
/// (2026-12-06). Found in the text itself, so it works for every question,
/// in free play, duels and old ids alike.
library;

import '../strings.dart';

/// One explained term.
typedef MathTerm = ({String term, String meaning});

/// What sets a term off in a question text, and the term.
final List<(RegExp, MathTerm)> _terms = [
  for (final (pattern, term) in AppStrings.mathTerms)
    (RegExp(pattern, caseSensitive: false, unicode: true), term),
];

/// The terms of [text] that are explained, in a fixed order, each once.
List<MathTerm> mathTermsOf(String text) => [
  for (final (pattern, term) in _terms)
    if (pattern.hasMatch(text)) term,
];
