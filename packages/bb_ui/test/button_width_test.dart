// SecondaryButton, Segmented and TextBtn are as wide as their content under
// loose constraints (`expand` makes the first two fill); ZoomControl and TextBtn
// are as tall as their own content, not the height offered.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ping_support.dart';

const _width = 400.0;

Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(
    AppTheme(
      colors: AppColors.light,
      density: Density.pointer,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: _width,
            // A column puts loose width constraints on its children.
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [child],
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('SecondaryButton hugs its label unless told to expand', (
    tester,
  ) async {
    const button = SecondaryButton(label: 'Cancel', intent: Ping());
    await _pump(tester, button);
    expect(tester.getSize(find.byType(SecondaryButton)).width, lessThan(200));

    await _pump(
      tester,
      const SecondaryButton(label: 'Cancel', intent: Ping(), expand: true),
    );
    expect(tester.getSize(find.byType(SecondaryButton)).width, _width);
  });

  testWidgets('Segmented hugs its segments unless told to expand', (
    tester,
  ) async {
    Segmented<int> segmented({required bool expand}) => Segmented<int>(
      value: 1,
      options: const [
        SegmentOption(value: 1, label: 'One'),
        SegmentOption(value: 2, label: 'Two'),
      ],
      intent: (v) => Ping(v),
      expand: expand,
    );
    await _pump(tester, segmented(expand: false));
    expect(tester.getSize(find.byType(Segmented<int>)).width, lessThan(200));

    await _pump(tester, segmented(expand: true));
    expect(tester.getSize(find.byType(Segmented<int>)).width, _width);
  });

  testWidgets('TextBtn takes its content width, not the width offered', (
    tester,
  ) async {
    await _pump(tester, const TextBtn('Share', intent: Ping()));
    expect(tester.getSize(find.byType(TextBtn)).width, lessThan(200));
  });

  testWidgets('TextBtn takes its own height, not the height offered', (
    tester,
  ) async {
    await tester.pumpWidget(
      AppTheme(
        colors: AppColors.light,
        density: Density.pointer,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              height: 300,
              child: Align(
                alignment: Alignment.topLeft,
                child: const TextBtn('Share', intent: Ping()),
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(TextBtn)).height, lessThan(100));
  });

  testWidgets('ZoomControl takes its own height, not the height offered', (
    tester,
  ) async {
    await tester.pumpWidget(
      AppTheme(
        colors: AppColors.light,
        density: Density.pointer,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: _width,
              height: 300,
              child: Align(
                alignment: Alignment.topLeft,
                child: const ZoomControl(
                  zoom: 1,
                  zoomIn: Ping(),
                  zoomOut: Ping(),
                  label: Ping(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(ZoomControl)).height, lessThan(100));
  });
}
