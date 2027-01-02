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
  'PopIn': 'motion behind the dialogs, menus and command palette',
  'SlidingMark': 'motion behind Segmented and TabStrip',
  'BbParts': 'accessibility plumbing of BbCanvas',
  'RevealRow': 'scroll plumbing of ListReveal, draws nothing',
  'CodeFindBar': 'the search bar inside CodeView',
  'CodeGutter': 'the line numbers inside CodeView',
  'CodePane': 'what CodeView and CodeEditor share, draws nothing itself',
  'CodeKeys': 'the keys above a phone keyboard inside CodeEditor',
  'CodeSuggestions': 'the list of suggestions inside CodeEditor',
  'ActivityGroupView': 'chat widget shown in the agent gallery app',
  'AgentChatPane': 'chat widget shown in the agent gallery app',
  'AgentComposer': 'chat widget shown in the agent gallery app',
  'AgentContextPane': 'chat widget shown in the agent gallery app',
  'AgentWorkbench': 'chat widget shown in the agent gallery app',
  'AgentWorkspace': 'chat widget shown in the agent gallery app',
  'FairColumn': 'layout without a look, behind the cards of AgentChatPane',
  'FadingScrollView': 'scroll view inside the chat cards, shown with them',
  'AnchoredList': 'list without a look, shown in the agent gallery app',
  'ApprovalBar': 'chat widget shown in the agent gallery app',
  'ApprovalKeyPane': 'chat widget shown in the agent gallery app',
  'AssistantProse': 'chat widget shown in the agent gallery app',
  'BarSurface': 'chat widget shown in the agent gallery app',
  'BbThemeScope': 'chat widget shown in the agent gallery app',
  'ChatHeader': 'chat widget shown in the agent gallery app',
  'ChildQuestionRow': 'chat widget shown in the agent gallery app',
  'ChromeIcon': 'chat widget shown in the agent gallery app',
  'ChromeIconButton': 'chat widget shown in the agent gallery app',
  'CodeBlock': 'chat widget shown in the agent gallery app',
  'CompactionMarker': 'chat widget shown in the agent gallery app',
  'ComposerModeToggle': 'chat widget shown in the agent gallery app',
  'ComposerRefChip': 'chat widget shown in the agent gallery app',
  'ContextDetail': 'chat widget shown in the agent gallery app',
  'ContextHistory': 'chat widget shown in the agent gallery app',
  'ContextMeter': 'chat widget shown in the agent gallery app',
  'ContextMeterBar': 'chat widget shown in the agent gallery app',
  'ContextNow': 'chat widget shown in the agent gallery app',
  'ContextPane': 'chat widget shown in the agent gallery app',
  'ContextRow': 'chat widget shown in the agent gallery app',
  'ContextTimeline': 'chat widget shown in the agent gallery app',
  'CrewLedger': 'chat widget shown in the agent gallery app',
  'CrewStrip': 'chat widget shown in the agent gallery app',
  'CxFlash': 'chat widget shown in the agent gallery app',
  'CxGroup': 'chat widget shown in the agent gallery app',
  'CxNote': 'chat widget shown in the agent gallery app',
  'CxTag': 'chat widget shown in the agent gallery app',
  'DashedOutline': 'chat widget shown in the agent gallery app',
  'DecisionLine': 'chat widget shown in the agent gallery app',
  'DiffView': 'chat widget shown in the agent gallery app',
  'DisclosureChevron': 'chat widget shown in the agent gallery app',
  'EditsCard': 'chat widget shown in the agent gallery app',
  'EvidenceRow': 'chat widget shown in the agent gallery app',
  'ExecOutput': 'chat widget shown in the agent gallery app',
  'FileEditRow': 'chat widget shown in the agent gallery app',
  'HistoryBoundary': 'chat widget shown in the agent gallery app',
  'HistoryChapterCard': 'chat widget shown in the agent gallery app',
  'HistoryCurrentChapter': 'chat widget shown in the agent gallery app',
  'HistoryEpisodeCard': 'chat widget shown in the agent gallery app',
  'HistoryLegacyCard': 'chat widget shown in the agent gallery app',
  'InterruptedNotice': 'chat widget shown in the agent gallery app',
  'JumpToLatestButton': 'chat widget shown in the agent gallery app',
  'KitButton': 'chat widget shown in the agent gallery app',
  'KitIcon': 'chat widget shown in the agent gallery app',
  'LiveStrip': 'chat widget shown in the agent gallery app',
  'MarkdownList': 'chat widget shown in the agent gallery app',
  'MarkdownText': 'chat widget shown in the agent gallery app',
  'NoticeLineView': 'chat widget shown in the agent gallery app',
  'OutlineChapterCard': 'chat widget shown in the agent gallery app',
  'OutlineChapterHeading': 'chat widget shown in the agent gallery app',
  'OutlineFlash': 'chat widget shown in the agent gallery app',
  'OutlineList': 'chat widget shown in the agent gallery app',
  'OutlineMoreButton': 'chat widget shown in the agent gallery app',
  'OutlineSectionDivider': 'chat widget shown in the agent gallery app',
  'OutlineWhereStrip': 'chat widget shown in the agent gallery app',
  'PanelCard': 'chat widget shown in the agent gallery app',
  'Parked': 'wrapper without a look, internal to RailLayout and AgentWorkspace',
  'PlanChecklist': 'chat widget shown in the agent gallery app',
  'ProviderList': 'chat widget shown in the agent gallery app',
  'ProviderSettings': 'chat widget shown in the agent gallery app',
  'QuestionAnswerLines': 'chat widget shown in the agent gallery app',
  'QuestionPrompt': 'chat widget shown in the agent gallery app',
  'QueuedRow': 'chat widget shown in the agent gallery app',
  'RailLayout': 'chat widget shown in the agent gallery app',
  'RailShowButton': 'chat widget shown in the agent gallery app',
  'ReturnLine': 'chat widget shown in the agent gallery app',
  'SessionRail': 'chat widget shown in the agent gallery app',
  'SessionRow': 'chat widget shown in the agent gallery app',
  'StatusMark': 'chat widget shown in the agent gallery app',
  'SystemLineView': 'chat widget shown in the agent gallery app',
  'ThoughtLine': 'chat widget shown in the agent gallery app',
  'TouchRoom': 'chat widget shown in the agent gallery app',
  'TranscriptItemView': 'chat widget shown in the agent gallery app',
  'TranscriptList': 'chat widget shown in the agent gallery app',
  'TurnEnd': 'chat widget shown in the agent gallery app',
  'UsageByModel': 'chat widget shown in the agent gallery app',
  'UserBubble': 'chat widget shown in the agent gallery app',
  'WaitingLabel': 'chat widget shown in the agent gallery app',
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
      '../../packages/bb_mascots/lib',
    ]) {
      final scan = scanWidgetCoverage(
        libPath: lib,
        allowMissingTestDirectory: true,
        testPath: 'test/none',
      );
      for (final widget in scan.widgets) {
        final path = widget.source.replaceAll(r'\', '/');
        // Plumbing that bb_ui does not export.
        if (!const {
          'fields/field_box.dart',
          'foundation/route_focus.dart',
          'foundation/run_tracker.dart',
          'graph/graph_map.dart',
          'graph/graph_panel.dart',
          'icons/icon_motion.dart',
        }.contains(path)) {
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
    expect(find.text('Button'), findsNothing);
  });
}
