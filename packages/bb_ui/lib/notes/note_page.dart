// A note as a page of its own: a sheet on the desk.

import 'dart:ui' show SemanticsRole;

import 'package:flutter/semantics.dart' show SemanticsTag;
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../buttons/text_link.dart';
import '../layout/layout.dart';
import '../tokens.dart';
import 'note_blocks.dart';
import 'note_data.dart';
import 'note_parts.dart';
import 'note_text.dart';

/// A shared [note]: its title and icon, its properties and its blocks on a
/// sheet, with the app it was shared [from] over the sheet and under it. The
/// sheet fills a narrow window.
class NotePage extends StatelessWidget {
  const NotePage(
    this.note, {
    super.key,
    this.from,
    this.controller,
    this.onLinkTap,
    this.imageOf,
  });
  final Note note;
  final NoteFrom? from;
  final ScrollController? controller;
  final ValueChanged<String>? onLinkTap;
  final ImageProvider Function(String url)? imageOf;

  @override
  Widget build(BuildContext context) {
    final title = note.title.isEmpty ? 'Untitled' : note.title;
    return NoteDesk(
      controller: controller,
      child: SelectableRegion(
        selectionControls: emptyTextSelectionControls,
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          role: SemanticsRole.main,
          label: title,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            // Where the desk is taller than both, as in a narrow window, the
            // line stands at its foot.
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            mainAxisSize: MainAxisSize.min,
            children: [
              NoteSheet(
                above: from == null ? null : _app(context, from!),
                child: _article(context, title),
              ),
              if (from case final from?) _from(context, from),
            ],
          ),
        ),
      ),
    );
  }

  Widget _article(BuildContext context, String title) {
    final colors = context.colors;
    final style = tsDisplay(context.type.pageTitle, colors.textPrimary);
    final name = ts(
      context.type.ui,
      colors.textSecondary,
      weight: Weight.regular,
    );
    final value = ts(
      context.type.ui,
      colors.textPrimary,
      weight: Weight.regular,
    );
    return Semantics(
      container: true,
      explicitChildNodes: true,
      tagForChildren: const SemanticsTag('article'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            header: true,
            headingLevel: 1,
            child: NoteText([
              NoteSpan(note.icon == null ? title : '${note.icon} $title'),
            ], style: style),
          ),
          const Gap(Space.lg),
          if (note.properties.isNotEmpty) ...[
            Table(
              columnWidths: const {0: IntrinsicColumnWidth()},
              children: [
                for (final property in note.properties)
                  TableRow(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          Space.hair,
                          Space.xxs,
                          Space.xl,
                          Space.xxs,
                        ),
                        child: Text(property.name, style: name),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: Space.xxs,
                        ),
                        child: Text(property.value, style: value),
                      ),
                    ],
                  ),
              ],
            ),
            const Gap(Space.lg),
          ],
          NoteBlocks(note.blocks, onLinkTap: onLinkTap, imageOf: imageOf),
        ],
      ),
    );
  }

  /// The app's picture and name; the name leads to it where it has an address.
  Widget _app(BuildContext context, NoteFrom from) {
    final style = ts(
      context.type.uiSmall,
      context.colors.textSecondary,
      weight: Weight.regular,
    );
    final url = from.url, open = onLinkTap;
    final uri = url == null ? null : Uri.tryParse(url);
    // As wide as the name, so that only the name is a link.
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (from.icon case final icon?) ...[
          NoteMark(icon, image: imageOf?.call(icon)),
          const Gap(Space.xs),
        ],
        Flexible(
          child: uri == null
              ? Text(from.label, style: style)
              : TextLink(
                  from.label,
                  uri: uri,
                  style: style,
                  quiet: true,
                  intent: open == null ? null : Run(() => open(url!)),
                ),
        ),
      ],
    );
  }

  Widget _from(BuildContext context, NoteFrom from) => ColoredBox(
    color: context.colors.bgTertiary,
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.lg,
        vertical: Space.xl,
      ),
      child: NoteText(
        [const NoteSpan('Shared from '), NoteSpan(from.label, url: from.url)],
        style: ts(
          context.type.uiSmall,
          context.colors.textTertiary,
          weight: Weight.regular,
        ),
        onLinkTap: onLinkTap,
        align: TextAlign.center,
      ),
    ),
  );
}

/// The desk a note's page scrolls on: the theme's own, which stands off the
/// sheet further than a page's ground does. A narrow window has the sheet's
/// colour down to the page's foot, and the page is at least as tall as the
/// window.
class NoteDesk extends StatelessWidget {
  const NoteDesk({super.key, this.controller, required this.child});
  final ScrollController? controller;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final fills = constraints.maxWidth <= NoteSizes.fills;
      return ColoredBox(
        color: fills ? context.colors.bgPrimary : context.colors.bgTertiary,
        child: SingleChildScrollView(
          controller: controller,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: fills && constraints.hasBoundedHeight
                  ? constraints.maxHeight
                  : 0,
            ),
            child: child,
          ),
        ),
      );
    },
  );
}

/// The sheet a note lies on: in the middle of the desk with the kit's uneven
/// corners, or all of a narrow window.
class NoteSheet extends StatelessWidget {
  const NoteSheet({super.key, this.above, required this.child});

  /// What stands on the desk over the sheet, from its left edge.
  final Widget? above;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final fills = constraints.maxWidth <= NoteSizes.fills;
      final sheet = _column(
        Container(
          decoration: BlockDecoration(
            color: context.colors.bgPrimary,
            borderRadius: fills ? BorderRadius.zero : Radii.uneven(Radii.sheet),
          ),
          padding: fills
              ? NoteSizes.narrowSheetPadding
              : NoteSizes.sheetPadding,
          child: child,
        ),
      );
      final above = this.above;
      if (above == null) {
        return Padding(
          padding: EdgeInsets.only(top: fills ? 0 : Space.xxl),
          child: sheet,
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // A narrow window's desk has the sheet's colour, but not here.
          ColoredBox(
            color: context.colors.bgTertiary,
            child: _column(
              Padding(
                padding: EdgeInsets.symmetric(
                  // Over a sheet with no edge to see, in line with its words.
                  horizontal: fills ? NoteSizes.narrowSheetPadding.left : 0,
                  vertical: Space.md,
                ),
                child: Align(alignment: Alignment.centerLeft, child: above),
              ),
            ),
          ),
          sheet,
        ],
      );
    },
  );

  Widget _column(Widget child) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: NoteSizes.sheet),
      child: child,
    ),
  );
}
