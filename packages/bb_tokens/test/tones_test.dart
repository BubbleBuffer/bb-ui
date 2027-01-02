import 'dart:math' as math;

import 'package:bb_tokens/bb_tokens.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (math.max(x, y) + .05) / (math.min(x, y) + .05);
}

final _themes = {'light': AppColors.light, 'dark': AppColors.darkTheme};

void main() {
  test('text reads on every tone, also under the pointer and pressed', () {
    for (final MapEntry(key: name, value: c) in _themes.entries) {
      for (final tone in Tone.values) {
        final t = c.tone(tone);
        final on = c.on(tone);
        // The neutral surface is the kit's own; only its raised face is a tone.
        final faces = tone == Tone.neutral
            ? [t.fill]
            : [t.fill, t.hover, t.pressed];
        for (final face in faces) {
          expect(face.a, 1, reason: '$name $tone');
          for (final ink in [
            t.ink,
            t.quiet,
            t.link,
            on.textPrimary,
            on.textSecondary,
            on.accentInk,
            on.iconSecondary,
          ]) {
            expect(
              _contrast(ink, face),
              greaterThanOrEqualTo(4.5),
              reason: '$name $tone $ink on $face',
            );
          }
        }
      }
    }
  });

  test('no tone or page surface looks like the plain surface', () {
    for (final MapEntry(key: name, value: c) in _themes.entries) {
      final fills = [for (final tone in Tone.values) c.tone(tone).fill];
      for (var i = 0; i < fills.length; i++) {
        for (var j = 0; j < i; j++) {
          final a = fills[i], b = fills[j];
          final apart = math.sqrt(
            math.pow(a.r - b.r, 2) +
                math.pow(a.g - b.g, 2) +
                math.pow(a.b - b.b, 2),
          );
          expect(
            apart * 255,
            greaterThan(c.dark ? 11 : 20),
            reason: '$name ${Tone.values[i]} and ${Tone.values[j]}',
          );
        }
      }
      // What is set off on a page people read, against its sheet.
      final page = c.forPage();
      for (final (part, surface, inks) in [
        ('inline code', page.inlineCodeBg, [page.inlineCodeText]),
        (
          'code, a date or a table head',
          page.bgSecondary,
          [page.textPrimary, page.textSecondary, page.textTertiary],
        ),
      ]) {
        expect(
          _contrast(surface, page.bgPrimary),
          greaterThan(1.08),
          reason: '$name $part on the sheet',
        );
        for (final ink in inks) {
          expect(
            _contrast(ink, surface),
            greaterThanOrEqualTo(4.5),
            reason: '$name words on $part',
          );
        }
      }
    }
  });

  test('a neutral surface is the theme itself', () {
    expect(AppColors.light.on(Tone.neutral), same(AppColors.light));
    expect(AppColors.light.tone(Tone.neutral).fill, AppColors.light.bgElevated);
  });
}
