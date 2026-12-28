import 'package:aralik/core/mascot_look.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the default is the original philosopher, 011100000', () {
    expect(MascotLook.philosopher.code, '011100000');
    expect(MascotLook.parse(null), MascotLook.philosopher);
  });

  test('every look of 1.2.0 has its nine digits', () {
    var n = 0;
    for (final g in MascotGender.values) {
      for (final s in MascotSkin.values) {
        for (final b in MascotBeard.values.take(5)) {
          for (final m in MascotMoustache.values.take(5)) {
            for (final h in MascotHair.values.take(4)) {
              for (final t in MascotHat.values.take(4)) {
                for (final e in MascotEyes.values.take(4)) {
                  for (final l in MascotGlasses.values.take(6)) {
                    final look = MascotLook(
                      hairColor: MascotHairColor.values[n % 5],
                      gender: g,
                      skin: s,
                      beard: b,
                      moustache: m,
                      hair: h,
                      hat: t,
                      eyes: e,
                      glasses: l,
                    );
                    expect(look.code, hasLength(9));
                    expect(MascotLook.tryParse(look.code), look);
                    n++;
                  }
                }
              }
            }
          }
        }
      }
    }
    // 2 × 3 × 5 × 5 × 4 × 4 × 4 × 6, "none" counted where there is one;
    // the hair colour (× 5) cycles along.
    expect(n, 57600);
    for (final c in MascotHairColor.values) {
      final look = MascotLook.philosopher.copyWith(hairColor: c);
      expect(MascotLook.tryParse(look.code), look);
    }
  });

  test('a look with newer parts: 1.2.0 finds the nearest one first', () {
    const look = MascotLook(
      hair: MascotHair.mohawk,
      hat: MascotHat.wolf,
      glasses: MascotGlasses.gladiator,
      hairColor: MascotHairColor.pink,
      outfit: MascotOutfit.gold,
      extra: MascotExtra.comet,
    );
    // The server test has the same code (look.test.js).
    expect(look.code, '01111004401117d0b6b8');
    expect(MascotLook.tryParse(look.code), look);
    for (final f in MascotFeature.values) {
      for (var i = 0; i < f.options.length; i++) {
        final one = MascotLook.philosopher.withOption(f, i);
        expect(one.optionOf(f), i);
        expect(MascotLook.tryParse(one.code), one, reason: '$f $i');
        expect(
          MascotLook.tryParse(one.code.substring(0, 9)),
          isNotNull,
          reason: '$f $i',
        );
      }
    }
    // From a newer app: its classic look.
    expect(
      MascotLook.parse('01111004401117z0b6b8'),
      MascotLook.parse('011110044'),
    );
    expect(MascotLook.codeIn({'look': 'a', 'look2': 'b'}), 'b');
    expect(MascotLook.codeIn({'look': 'a'}), 'a');
  });

  test('hair that stands up takes off the hat that hides it', () {
    final fez = MascotLook.philosopher.copyWith(hat: MascotHat.fez);
    final hair = MascotFeature.hair;
    expect(fez.wearing(hair, MascotHair.mohawk.index).hat, MascotHat.none);
    expect(fez.wearing(hair, MascotHair.long.index).hat, MascotHat.fez);
    final crown = fez.copyWith(hat: MascotHat.crown);
    expect(crown.wearing(hair, MascotHair.mohawk.index).hat, MascotHat.crown);
  });

  test('a bad code draws the default', () {
    for (final bad in [
      '',
      '01110000', // the first eight-digit draft
      '0111000000',
      '211100000', // no third gender
      '000000060', // glasses 0…5
      '000000005', // hair colours 0…4
      '01110000x',
    ]) {
      expect(MascotLook.tryParse(bad), isNull, reason: bad);
      expect(MascotLook.parse(bad), MascotLook.philosopher);
    }
  });

  test('a woman never shows a beard or a moustache', () {
    final look = MascotLook.woman.copyWith(
      beard: MascotBeard.long,
      moustache: MascotMoustache.walrus,
    );
    expect(look.shownBeard, MascotBeard.none);
    expect(look.shownMoustache, MascotMoustache.none);
    // Kept, though: switching back to a man brings them back.
    expect(
      look.copyWith(gender: MascotGender.man).shownBeard,
      MascotBeard.long,
    );
  });

  test('changes wait three days; the first choice does not', () {
    final at = DateTime(2026, 11, 10, 12);
    expect(nextMascotChangeAfter(null, at), isNull);
    expect(
      nextMascotChangeAfter(at, at.add(const Duration(days: 2))),
      DateTime(2026, 11, 13, 12),
    );
    expect(nextMascotChangeAfter(at, at.add(const Duration(days: 3))), isNull);
  });
}
