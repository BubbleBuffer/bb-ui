import 'dart:math' as math;

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(Widget child) => Directionality(
    textDirection: TextDirection.ltr,
    child: AppTheme(
      colors: AppColors.light,
      density: Density.pointer,
      child: Center(child: child),
    ),
  );

  BlockDecoration face(WidgetTester t, Type of) => t
      .widgetList<Container>(
        find.descendant(of: find.byType(of), matching: find.byType(Container)),
      )
      .map((c) => c.decoration)
      .whereType<BlockDecoration>()
      .first;

  testWidgets('every status reads on a card in every tone', (t) async {
    for (final c in [AppColors.light, AppColors.darkTheme]) {
      for (final kind in StatusKind.values) {
        late double plain;
        for (final tone in Tone.values) {
          await t.pumpWidget(
            Directionality(
              textDirection: TextDirection.ltr,
              child: AppTheme(
                colors: c,
                density: Density.pointer,
                child: Center(
                  child: ToneScope(
                    tone: tone,
                    child: StatusPill('Word', kind: kind),
                  ),
                ),
              ),
            ),
          );
          final fill = Color.alphaBlend(
            face(t, StatusPill).color!,
            c.tone(tone).fill,
          );
          final a = fill.computeLuminance();
          final b = t
              .widget<Text>(find.text('Word'))
              .style!
              .color!
              .computeLuminance();
          final contrast = (math.max(a, b) + .05) / (math.min(a, b) + .05);
          if (tone == Tone.neutral) plain = contrast;
          // No tone may cost a status its contrast.
          expect(
            contrast,
            greaterThanOrEqualTo(math.min(4.5, plain - .01)),
            reason: '${c.dark ? 'dark' : 'light'} $kind $tone, plain $plain',
          );
        }
      }
    }
  });

  testWidgets('a pill keeps its status colour on every tone', (t) async {
    final c = AppColors.light;
    await t.pumpWidget(host(const StatusPill('Draft', tone: Tone.sky)));
    expect(face(t, StatusPill).color, c.tone(Tone.sky).fill);
    await t.pumpWidget(
      host(const StatusPill('Failed', kind: StatusKind.danger, tone: Tone.sky)),
    );
    expect(face(t, StatusPill).color, c.dangerBg);
  });

  testWidgets('a toned button is neutral only: danger keeps its fill', (
    t,
  ) async {
    final c = AppColors.light;
    Future<Color?> fill(Button button) async {
      await t.pumpWidget(host(button));
      return t.widget<Hover>(find.byType(Hover)).background;
    }

    final go = Run(() {});
    expect(
      await fill(
        Button.secondary(label: 'Sort', intent: go, fillTone: Tone.sun),
      ),
      c.tone(Tone.sun).fill,
    );
    expect(
      await fill(
        Button(
          label: 'Delete',
          intent: go,
          tone: ButtonTone.danger,
          fill: true,
          fillTone: Tone.sun,
        ),
      ),
      c.palette.dangerInk,
    );
  });

  testWidgets('a card hands its rows the quiet ink of its tone', (t) async {
    late Color quiet;
    await t.pumpWidget(
      host(
        TitledCard(
          title: 'Sound',
          icon: Ico.bell,
          tone: Tone.moss,
          action: Button.quiet(label: 'Reset', intent: Run(() {})),
          children: [
            Builder(
              builder: (context) {
                quiet = context.colors.textSecondary;
                return const Text('Row');
              },
            ),
            const Text('Other row'),
          ],
        ),
      ),
    );
    expect(quiet, AppColors.light.tone(Tone.moss).quiet);
    expect(find.byType(HLine), findsOneWidget);
  });
}
