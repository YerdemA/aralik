import 'package:flutter/material.dart';

import '../core/season.dart';
import '../core/season_look.dart';
import '../core/strings.dart';

Color _colour(Season season) => season == Season.eid
    ? SeasonLook.eid.hero.first
    : SeasonLook.ramadan.hero.last;

IconData _icon(Season season) =>
    season == Season.eid ? Icons.celebration_rounded : Icons.nightlight_round;

/// Says which event something belongs to.
class SeasonTag extends StatelessWidget {
  const SeasonTag({super.key, required this.season});

  final Season season;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: _colour(season),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_icon(season), size: 13, color: Colors.white),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              AppStrings.seasonOnly(season),
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    ),
  );
}

/// The same as a small round mark, for a tile with no room for words.
class SeasonMark extends StatelessWidget {
  const SeasonMark({super.key, required this.season});

  final Season season;

  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: 11,
    backgroundColor: _colour(season),
    child: Icon(_icon(season), size: 13, color: Colors.white),
  );
}
