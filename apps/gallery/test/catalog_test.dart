import 'package:bb_ui_gallery/catalog/catalog_app.dart';
import 'package:bb_ui_gallery/catalog/catalog_tokens.dart';
import 'package:bb_ui_gallery/catalog/registry.dart';
import 'package:bb_ui_testing/src/coverage.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport, RenderBox;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Public widgets that are not catalog entries, and why.
const _allowlist = {
  'RouteDismissActions': 'plumbing behind showPopover and showSheet',
  'BbParts': 'accessibility plumbing of BbCanvas',
};

void main() {
  test('every public widget has a catalog entry or a reason', () {
    final registered = {
      for (final section in sections)
        for (final entry in section.entries) ...entry.names,
    };
    final declared = <String>{};
    for (final lib in const [
      '../../packages/bb_ui/lib',
      '../../packages/bb_tokens/lib',
    ]) {
      final scan = scanWidgetCoverage(
        libPath: lib,
        allowMissingTestDirectory: true,
        testPath: 'test/none',
      );
      for (final widget in scan.widgets) {
        final path = widget.source.replaceAll(r'\', '/');
        // src/ holds plumbing that bb_ui does not export.
        if (!path.startsWith('src/') && !path.contains('/src/')) {
          declared.add(widget.name);
        }
      }
    }
    final missing = declared
        .difference(registered)
        .difference(_allowlist.keys.toSet());
    expect(
      missing,
      isEmpty,
      reason: 'Add a catalog entry, or an allowlist line with a reason.',
    );
    expect(
      _allowlist.keys.where(
        (n) => !declared.contains(n) || registered.contains(n),
      ),
      isEmpty,
      reason: 'The allowlist holds a widget that is gone or has an entry.',
    );
  });

  test('every record has a summary that ends with a full stop and is at most '
      '140 characters', () {
    for (final section in sections) {
      for (final entry in section.entries) {
        final summary = entry.summary;
        expect(summary, isNotNull, reason: '${entry.name} summary');
        expect(summary, endsWith('.'), reason: '${entry.name} summary');
        expect(
          summary!.length,
          lessThanOrEqualTo(140),
          reason: '${entry.name} summary',
        );
      }
    }
  });

  for (final dark in [false, true]) {
    for (final width in [390.0, 1280.0]) {
      testWidgets('every section scrolls into view, dark=$dark at $width', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          CatalogApp(initialLink: '/', initialDark: dark),
        );
        await tester.pump(const Duration(milliseconds: 50));
        final scrollable = tester
            .stateList<ScrollableState>(find.byType(Scrollable))
            .reduce(
              (a, b) => a.position.maxScrollExtent >= b.position.maxScrollExtent
                  ? a
                  : b,
            );
        final max = scrollable.position.maxScrollExtent;
        for (var at = 0.0; at < max; at += 600) {
          scrollable.position.jumpTo(at);
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('a deep link opens at its entry and search filters', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const CatalogApp(initialLink: '/MenuItem'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    final scrollable = tester
        .stateList<ScrollableState>(find.byType(Scrollable))
        .reduce(
          (a, b) =>
              a.position.maxScrollExtent >= b.position.maxScrollExtent ? a : b,
        );
    expect(scrollable.position.pixels, greaterThan(0));

    // The heading of a late section ends where the link says, once the page
    // has settled, with the normal gap below the top.
    await tester.pumpWidget(
      CatalogApp(key: UniqueKey(), initialLink: '/icons'),
    );
    for (var i = 0; i < 120; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    // The section heading is the 'Icons' text at the left edge of the page.
    final heading = find
        .text('Icons')
        .evaluate()
        .map((e) => e.renderObject! as RenderBox)
        .where((box) => box.localToGlobal(Offset.zero).dx >= Chrome.sidebar)
        .reduce(
          (a, b) =>
              a.localToGlobal(Offset.zero).dx <= b.localToGlobal(Offset.zero).dx
              ? a
              : b,
        );
    final viewport = RenderAbstractViewport.maybeOf(heading)! as RenderBox;
    expect(
      heading.localToGlobal(Offset.zero).dy -
          viewport.localToGlobal(Offset.zero).dy,
      closeTo(Chrome.anchorGap, 1),
    );

    await tester.pumpWidget(
      CatalogApp(key: UniqueKey(), initialLink: '/MenuItem'),
    );
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.enterText(find.byType(EditableText).first, 'Spinner');
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Spinner'), findsWidgets);
    expect(find.text('PrimaryButton'), findsNothing);
  });
}
