/// When to ask for a store rating (data/store_review.dart). Pure rules.
///
/// Both stores decide themselves whether their dialog appears and never
/// tell the app (iOS shows it at most three times a year). So it is asked
/// for rarely, and only at the end of something: a finished daily set.
library;

/// Finished daily sets before the first request.
const reviewMinDays = 3;

/// Points of the day's set from which it was a good moment.
const reviewMinPoints = 250;

/// Days between two requests.
const reviewEveryDays = 120;

/// Whether to ask now, after finishing [today]'s set with [points].
/// [lastAsked] is the day index of the last request, or null.
bool shouldAskReview({
  required int completedDays,
  required int points,
  required int today,
  required int? lastAsked,
}) =>
    completedDays >= reviewMinDays &&
    points >= reviewMinPoints &&
    (lastAsked == null || today - lastAsked >= reviewEveryDays);
