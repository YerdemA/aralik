/// The player's own mascot: the philosopher with chosen features.
///
/// Stored and sent as a code (see [MascotLook.code]): nine digits, one per
/// feature, e.g. `011100000` for the default philosopher, and for a look
/// with newer parts eleven more characters. Opponents see it in duels and
/// tournaments; a code that does not parse draws the default.
///
/// Every enum below only grows at its end: the codes are the indexes. Most
/// parts added after 1.2.0 are earned (core/mascot_parts.dart).
library;

enum MascotGender { man, woman }

/// Skin tones, light to dark; [medium] is the original philosopher.
enum MascotSkin { light, medium, dark }

/// Beards; [full] is the original round white beard.
enum MascotBeard { none, full, short, goatee, long, braided, curled }

/// Moustaches; [classic] is the original.
enum MascotMoustache {
  none,
  classic,
  pencil,
  handlebar,
  walrus,
  surreal,
  crescent,
}

/// Hair; [tufts] is the original bald head with two tufts.
enum MascotHair { tufts, curly, long, bun, spiky, braids, pompadour, mohawk }

enum MascotHat {
  none,
  fez,
  mortarboard,
  beret,
  cap,
  cowboy,
  party,
  chef,
  hardHat,
  pirate,
  laurel,
  crown,
  headband,
  wolf,
  takke,
  crescentCrown,
}

/// How open eyes look (closed, laughing eyes keep their arcs).
enum MascotEyes { dots, round, almond, sleepy, fierce, stars }

/// Glasses: thin gold wire, thick black frames, reading glasses on a
/// cord, aviator sunglasses, a monocle.
enum MascotGlasses {
  none,
  round,
  square,
  halfMoon,
  sunglasses,
  monocle,
  heart,
  threeD,
  star,
  eyepatch,
  pixel,
  gladiator,
  scope,
  crescent,
  candy,
}

/// For hair, beard and moustache; [white] is the original philosopher's.
enum MascotHairColor {
  white,
  black,
  brown,
  blonde,
  red,
  blue,
  pink,
  green,
  purple,
}

/// What he wears; [classic] is the terracotta toga (a woman's is plum).
enum MascotOutfit {
  classic,
  blue,
  green,
  black,
  striped,
  starry,
  jersey,
  tuxedo,
  kaftan,
  armor,
  formula,
  gold,
  mahya,
  festive,
}

/// Something round the neck, on the shoulder or by the head.
enum MascotExtra {
  none,
  scarf,
  bowTie,
  medal,
  parrot,
  owl,
  chain,
  knight,
  comet,
  lantern,
  drum,
  rooster,
  balloons,
}

/// The features in the order of the code; the first nine are 1.2.0's.
enum MascotFeature {
  gender(MascotGender.values),
  skin(MascotSkin.values),
  beard(MascotBeard.values),
  moustache(MascotMoustache.values),
  hair(MascotHair.values),
  hat(MascotHat.values),
  eyes(MascotEyes.values),
  glasses(MascotGlasses.values),
  hairColor(MascotHairColor.values),
  outfit(MascotOutfit.values),
  extra(MascotExtra.values);

  const MascotFeature(this.options);

  final List<Enum> options;
}

class MascotLook {
  const MascotLook({
    this.gender = MascotGender.man,
    this.skin = MascotSkin.medium,
    this.beard = MascotBeard.full,
    this.moustache = MascotMoustache.classic,
    this.hair = MascotHair.tufts,
    this.hat = MascotHat.none,
    this.eyes = MascotEyes.dots,
    this.glasses = MascotGlasses.none,
    this.hairColor = MascotHairColor.white,
    this.outfit = MascotOutfit.classic,
    this.extra = MascotExtra.none,
  });

  /// The original philosopher (the app icon).
  static const philosopher = MascotLook();

  /// A starting point when the player picks a woman.
  static const woman = MascotLook(
    gender: MascotGender.woman,
    beard: MascotBeard.none,
    moustache: MascotMoustache.none,
    hair: MascotHair.long,
    eyes: MascotEyes.almond,
    hairColor: MascotHairColor.brown,
  );

  final MascotGender gender;
  final MascotSkin skin;
  final MascotBeard beard;
  final MascotMoustache moustache;
  final MascotHair hair;
  final MascotHat hat;
  final MascotEyes eyes;
  final MascotGlasses glasses;
  final MascotHairColor hairColor;
  final MascotOutfit outfit;
  final MascotExtra extra;

  bool get isWoman => gender == MascotGender.woman;

  /// The beard drawn: a woman has none whatever is stored.
  MascotBeard get shownBeard => isWoman ? MascotBeard.none : beard;

  MascotMoustache get shownMoustache =>
      isWoman ? MascotMoustache.none : moustache;

  Enum _value(MascotFeature f) => switch (f) {
    MascotFeature.gender => gender,
    MascotFeature.skin => skin,
    MascotFeature.beard => beard,
    MascotFeature.moustache => moustache,
    MascotFeature.hair => hair,
    MascotFeature.hat => hat,
    MascotFeature.eyes => eyes,
    MascotFeature.glasses => glasses,
    MascotFeature.hairColor => hairColor,
    MascotFeature.outfit => outfit,
    MascotFeature.extra => extra,
  };

  /// The chosen option of [f], as its index.
  int optionOf(MascotFeature f) => _value(f).index;

  /// This look with option [i] of [f].
  MascotLook withOption(MascotFeature f, int i) => switch (f) {
    MascotFeature.gender => copyWith(gender: MascotGender.values[i]),
    MascotFeature.skin => copyWith(skin: MascotSkin.values[i]),
    MascotFeature.beard => copyWith(beard: MascotBeard.values[i]),
    MascotFeature.moustache => copyWith(moustache: MascotMoustache.values[i]),
    MascotFeature.hair => copyWith(hair: MascotHair.values[i]),
    MascotFeature.hat => copyWith(hat: MascotHat.values[i]),
    MascotFeature.eyes => copyWith(eyes: MascotEyes.values[i]),
    MascotFeature.glasses => copyWith(glasses: MascotGlasses.values[i]),
    MascotFeature.hairColor => copyWith(hairColor: MascotHairColor.values[i]),
    MascotFeature.outfit => copyWith(outfit: MascotOutfit.values[i]),
    MascotFeature.extra => copyWith(extra: MascotExtra.values[i]),
  };

  /// Whether the hat hides the top of the hair.
  bool get hairCovered => switch (hat) {
    MascotHat.none ||
    MascotHat.laurel ||
    MascotHat.crown ||
    MascotHat.crescentCrown ||
    MascotHat.headband => false,
    _ => true,
  };

  /// [withOption] as the player picks it: hair that stands up takes off a
  /// hat that would hide it.
  MascotLook wearing(MascotFeature f, int i) {
    final look = withOption(f, i);
    final stands = switch (look.hair) {
      MascotHair.spiky || MascotHair.pompadour || MascotHair.mohawk => true,
      _ => false,
    };
    return f == MascotFeature.hair && stands && look.hairCovered
        ? look.copyWith(hat: MascotHat.none)
        : look;
  }

  /// The nearest look 1.2.0 can draw.
  MascotLook get _classic => MascotLook(
    gender: gender,
    skin: skin,
    beard: switch (beard) {
      MascotBeard.braided => MascotBeard.long,
      MascotBeard.curled => MascotBeard.full,
      _ => beard,
    },
    moustache: switch (moustache) {
      MascotMoustache.surreal => MascotMoustache.handlebar,
      MascotMoustache.crescent => MascotMoustache.walrus,
      _ => moustache,
    },
    hair: switch (hair) {
      MascotHair.braids => MascotHair.long,
      MascotHair.spiky ||
      MascotHair.pompadour ||
      MascotHair.mohawk => MascotHair.curly,
      _ => hair,
    },
    hat: switch (hat) {
      MascotHat.none ||
      MascotHat.fez ||
      MascotHat.mortarboard ||
      MascotHat.beret => hat,
      _ => MascotHat.none,
    },
    eyes: switch (eyes) {
      MascotEyes.fierce || MascotEyes.stars => MascotEyes.dots,
      _ => eyes,
    },
    glasses: switch (glasses) {
      MascotGlasses.heart ||
      MascotGlasses.star ||
      MascotGlasses.crescent ||
      MascotGlasses.candy => MascotGlasses.round,
      MascotGlasses.threeD => MascotGlasses.square,
      MascotGlasses.pixel ||
      MascotGlasses.gladiator => MascotGlasses.sunglasses,
      MascotGlasses.eyepatch || MascotGlasses.scope => MascotGlasses.monocle,
      _ => glasses,
    },
    hairColor: switch (hairColor) {
      MascotHairColor.blue || MascotHairColor.purple => MascotHairColor.black,
      MascotHairColor.pink => MascotHairColor.red,
      MascotHairColor.green => MascotHairColor.brown,
      _ => hairColor,
    },
  );

  /// Nine digits, one per feature, as 1.2.0 knows them. A look it could not
  /// draw has the nearest one there, then its own options: one base-36
  /// character for each [MascotFeature].
  String get code {
    String digits(MascotLook look) => [
      for (final f in MascotFeature.values) look.optionOf(f).toRadixString(36),
    ].join();
    final full = digits(this), classic = digits(_classic);
    final nine = classic.substring(0, _sizes.length);
    return full == classic ? nine : '$nine$full';
  }

  /// 1.2.0's options per digit; the server's look.js has the same list.
  static const _sizes = [2, 3, 5, 5, 4, 4, 4, 6, 5];

  /// The options at the start of [code], or null when one does not exist.
  static MascotLook? _read(String code, List<int> sizes) {
    var look = philosopher;
    for (final (i, size) in sizes.indexed) {
      final v = int.tryParse(code[i], radix: 36);
      if (v == null || v >= size) return null;
      look = look.withOption(MascotFeature.values[i], v);
    }
    return look;
  }

  /// The look of [code], or null when it is not a valid code. One with
  /// parts only a newer app knows gives the nearest 1.2.0 look.
  static MascotLook? tryParse(String? code) {
    final nine = _sizes.length;
    if (code == null) return null;
    if (code.length != nine &&
        code.length < nine + MascotFeature.values.length) {
      return null;
    }
    final classic = _read(code, _sizes);
    if (classic == null || code.length == nine) return classic;
    return _read(code.substring(nine), [
          for (final f in MascotFeature.values) f.options.length,
        ]) ??
        classic;
  }

  /// The code in a server message: `look2` when the look has parts 1.2.0
  /// cannot draw (`look` is then the nearest one it can).
  static String? codeIn(Map<Object?, Object?> json) =>
      (json['look2'] ?? json['look']) as String?;

  /// The look of [code], or the default philosopher.
  static MascotLook parse(String? code) => tryParse(code) ?? philosopher;

  MascotLook copyWith({
    MascotGender? gender,
    MascotSkin? skin,
    MascotBeard? beard,
    MascotMoustache? moustache,
    MascotHair? hair,
    MascotHat? hat,
    MascotEyes? eyes,
    MascotGlasses? glasses,
    MascotHairColor? hairColor,
    MascotOutfit? outfit,
    MascotExtra? extra,
  }) => MascotLook(
    gender: gender ?? this.gender,
    skin: skin ?? this.skin,
    beard: beard ?? this.beard,
    moustache: moustache ?? this.moustache,
    hair: hair ?? this.hair,
    hat: hat ?? this.hat,
    eyes: eyes ?? this.eyes,
    glasses: glasses ?? this.glasses,
    hairColor: hairColor ?? this.hairColor,
    outfit: outfit ?? this.outfit,
    extra: extra ?? this.extra,
  );

  @override
  bool operator ==(Object other) => other is MascotLook && other.code == code;

  @override
  int get hashCode => code.hashCode;

  @override
  String toString() => 'MascotLook($code)';
}

/// How often the mascot may change, like the user name.
const mascotChangeEvery = Duration(days: 3);

/// When a mascot last changed at [changedAt] may change again, or null
/// when it may change now. The first choice is not a change.
DateTime? nextMascotChangeAfter(DateTime? changedAt, DateTime now) {
  if (changedAt == null) return null;
  final at = changedAt.add(mascotChangeEvery);
  return now.isBefore(at) ? at : null;
}
