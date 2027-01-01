// Markdown behind an interface. The default renderer is lean: paragraphs,
// headings, bullet and numbered lists, block quotes, fenced code, rules, and
// `code`, **bold**, *italic* and [links](url) inline. Anything richer (tables,
// images) is a host's own MarkdownRenderer.

import 'dart:ui' show SemanticsRole;

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../shared/row_parts.dart';
import '../theme/kit_tokens.dart';
import '../theme/theme.dart';
import 'code_block.dart';

/// How many characters a backslash escape spans.
const _escapeLength = 2;

/// The deepest heading rank that still uses the h3 style.
const _headingBodyRank = 2;

/// The deepest a markdown list nests, and one counter per level.
const _maxListDepth = 3;
const _listCounterSlots = _maxListDepth + 1;

final _pathLine = RegExp(r':(\d+)(?::\d+)?$');
final _pathDrive = RegExp(r'^[A-Za-z]:[\\/]');
final _pathScheme = RegExp(r'^[A-Za-z][A-Za-z0-9+.-]*:');
final _pathSpace = RegExp(r'\s');
final _pathExtension = RegExp(r'\.[A-Za-z0-9]+$');

/// Extensions that make a bare file name a path without a separator.
const _knownPathExtensions = {
  'adoc',
  'bash',
  'bat',
  'c',
  'cc',
  'cfg',
  'cjs',
  'clj',
  'cmd',
  'conf',
  'cpp',
  'cs',
  'css',
  'csv',
  'cxx',
  'dart',
  'env',
  'erl',
  'ex',
  'exs',
  'fish',
  'go',
  'gql',
  'gradle',
  'graphql',
  'h',
  'hh',
  'hpp',
  'hs',
  'htm',
  'html',
  'ini',
  'java',
  'js',
  'json',
  'jsx',
  'kt',
  'kts',
  'less',
  'lock',
  'log',
  'lua',
  'm',
  'markdown',
  'md',
  'mjs',
  'ml',
  'mm',
  'nim',
  'php',
  'pl',
  'proto',
  'ps1',
  'py',
  'r',
  'rb',
  'rs',
  'rst',
  'sass',
  'scala',
  'scss',
  'sh',
  'sql',
  'svelte',
  'swift',
  'tex',
  'toml',
  'ts',
  'tsv',
  'tsx',
  'txt',
  'v',
  'vue',
  'xml',
  'yaml',
  'yml',
  'zig',
  'zsh',
};

/// Reads inline code as a file path, returning `(path, line)`, or null when it
/// is not a path.
///
/// A path has no spaces unless it starts with a drive (`C:\`) or `/`, and
/// either contains `/` or `\` or is a bare name with a known code or text
/// extension. A trailing `:12` or `:12:5` gives the line. No URL scheme is
/// accepted, and a relative path with a separator needs an extension in its
/// last part, a trailing separator, or a `./`, `../` or `~/` start.
(String, int?)? parseFilePath(String text) {
  var value = text.trim();
  if (value.isEmpty) return null;
  int? line;
  final suffix = _pathLine.firstMatch(value);
  if (suffix != null) {
    line = int.parse(suffix.group(1)!);
    value = value.substring(0, suffix.start);
    if (value.isEmpty) return null;
  }
  final drive = _pathDrive.hasMatch(value);
  final slash = value.startsWith('/') || value.startsWith(r'\');
  if (!drive && !slash && _pathScheme.hasMatch(value)) return null;
  if (value.contains(_pathSpace) && !drive && !value.startsWith('/')) {
    return null;
  }
  final hasSeparator = value.contains('/') || value.contains(r'\');
  if (!hasSeparator) {
    final dot = value.lastIndexOf('.');
    if (dot <= 0 || dot == value.length - 1) return null;
    final extension = value.substring(dot + 1).toLowerCase();
    return _knownPathExtensions.contains(extension) ? (value, line) : null;
  }
  if (drive) return (value, line);
  final endsWithSeparator = value.endsWith('/') || value.endsWith(r'\');
  final lastPart = value.split(RegExp(r'[\\/]')).last;
  final hasExtension = _pathExtension.hasMatch(lastPart);
  if (slash) {
    return endsWithSeparator || hasExtension ? (value, line) : null;
  }
  final startsRelative =
      value.startsWith('./') ||
      value.startsWith('../') ||
      value.startsWith('~/') ||
      value.startsWith(r'.\') ||
      value.startsWith(r'..\') ||
      value.startsWith(r'~\');
  return endsWithSeparator || hasExtension || startsRelative
      ? (value, line)
      : null;
}

/// Turns markdown text into widgets (`.prose` in the mockup). The kit calls
/// it for assistant messages and child results.
abstract interface class MarkdownRenderer {
  /// Builds [markdown]. [streaming] is true while the text is still arriving,
  /// so an unfinished construct (an open code fence) must render as it is.
  /// [onLinkTap] gets the target of a tapped link.
  Widget build(
    BuildContext context,
    String markdown, {
    bool streaming = false,
    ValueChanged<String>? onLinkTap,
  });
}

/// Gives the inline code under it an [onPathTap] handler.
class PathTapScope extends InheritedWidget {
  const PathTapScope({
    super.key,
    required this.onPathTap,
    required super.child,
  });

  /// The handler for inline code that is a file path.
  final void Function(String path, int? line)? onPathTap;

  /// The nearest scope above [context], or null.
  static PathTapScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PathTapScope>();

  @override
  bool updateShouldNotify(PathTapScope oldWidget) =>
      oldWidget.onPathTap != onPathTap;
}

/// The default [MarkdownRenderer].
class LeanMarkdownRenderer implements MarkdownRenderer {
  const LeanMarkdownRenderer({this.body});

  /// The style of running text; null for the chat's own.
  final TextStyle? body;

  @override
  Widget build(
    BuildContext context,
    String markdown, {
    bool streaming = false,
    ValueChanged<String>? onLinkTap,
  }) => _Prose(
    blocks: parseMarkdownBlocks(markdown),
    body: body,
    onLinkTap: onLinkTap,
  );
}

// ---------------------------------------------------------------- blocks

sealed class MdBlock {
  const MdBlock();
}

class MdParagraph extends MdBlock {
  const MdParagraph(this.text);
  final String text;
}

class MdHeading extends MdBlock {
  const MdHeading(this.level, this.text);
  final int level;
  final String text;
}

class MdListItem {
  const MdListItem(this.level, this.text);
  final int level;
  final String text;
}

class MdList extends MdBlock {
  const MdList({required this.ordered, required this.items, this.start = 1});
  final bool ordered;
  final int start;
  final List<MdListItem> items;
}

class MdQuote extends MdBlock {
  const MdQuote(this.text);
  final String text;
}

class MdCode extends MdBlock {
  const MdCode(this.code, this.language);
  final String code;
  final String? language;
}

class MdRule extends MdBlock {
  const MdRule();
}

final _fence = RegExp(r'^\s*(`{3,}|~{3,})\s*([^`\s]*)');
final _heading = RegExp(r'^\s{0,3}(#{1,6})\s+(.*?)\s*#*\s*$');
final _bullet = RegExp(r'^(\s*)[-*+]\s+(.*)$');
final _numbered = RegExp(r'^(\s*)(\d{1,9})[.)]\s+(.*)$');
final _quote = RegExp(r'^\s{0,3}>\s?(.*)$');
final _rule = RegExp(r'^\s{0,3}([-*_])(\s*\1){2,}\s*$');

/// Splits [source] into blocks. An unterminated fence runs to the end, so a
/// streaming message renders its code as it arrives.
List<MdBlock> parseMarkdownBlocks(String source) {
  final lines = source.replaceAll('\r\n', '\n').split('\n');
  final blocks = <MdBlock>[];
  final para = <String>[];
  var i = 0;

  void flushPara() {
    if (para.isEmpty) return;
    blocks.add(MdParagraph(para.join(' ')));
    para.clear();
  }

  while (i < lines.length) {
    final line = lines[i];
    final fence = _fence.firstMatch(line);
    if (fence != null) {
      flushPara();
      final marker = fence.group(1)!;
      final lang = fence.group(2);
      final body = <String>[];
      i++;
      while (i < lines.length &&
          !lines[i].trimLeft().startsWith(marker[0] * marker.length)) {
        body.add(lines[i]);
        i++;
      }
      i++; // the closing fence, or past the end
      blocks.add(
        MdCode(body.join('\n'), lang == null || lang.isEmpty ? null : lang),
      );
      continue;
    }
    if (line.trim().isEmpty) {
      flushPara();
      i++;
      continue;
    }
    if (_rule.hasMatch(line) && !_bullet.hasMatch(line)) {
      flushPara();
      blocks.add(const MdRule());
      i++;
      continue;
    }
    final head = _heading.firstMatch(line);
    if (head != null) {
      flushPara();
      blocks.add(MdHeading(head.group(1)!.length, head.group(2)!));
      i++;
      continue;
    }
    if (_quote.hasMatch(line)) {
      flushPara();
      final quoted = <String>[];
      while (i < lines.length && _quote.hasMatch(lines[i])) {
        quoted.add(_quote.firstMatch(lines[i])!.group(1)!);
        i++;
      }
      blocks.add(MdQuote(quoted.join(' ')));
      continue;
    }
    if (_bullet.hasMatch(line) || _numbered.hasMatch(line)) {
      flushPara();
      final ordered = !_bullet.hasMatch(line);
      final items = <MdListItem>[];
      var start = 1;
      if (ordered) start = int.parse(_numbered.firstMatch(line)!.group(2)!);
      while (i < lines.length) {
        final l = lines[i];
        final b = _bullet.firstMatch(l);
        final n = _numbered.firstMatch(l);
        if (b != null || n != null) {
          final indent = (b?.group(1) ?? n!.group(1)!).length;
          final text = b?.group(2) ?? n!.group(3)!;
          items.add(
            MdListItem((indent ~/ 2).clamp(0, _maxListDepth).toInt(), text),
          );
          i++;
        } else if (l.trim().isNotEmpty &&
            l.startsWith('  ') &&
            items.isNotEmpty) {
          final last = items.removeLast();
          items.add(MdListItem(last.level, '${last.text} ${l.trim()}'));
          i++;
        } else {
          break;
        }
      }
      blocks.add(MdList(ordered: ordered, items: items, start: start));
      continue;
    }
    para.add(line.trim());
    i++;
  }
  flushPara();
  return blocks;
}

// ---------------------------------------------------------------- inline

/// A run of inline markdown.
class MdSpan {
  const MdSpan(
    this.text, {
    this.bold = false,
    this.italic = false,
    this.code = false,
    this.link,
  });
  final String text;
  final bool bold, italic, code;
  final String? link;
}

/// Splits one block's text into styled runs.
List<MdSpan> parseMarkdownInline(String s) {
  final out = <MdSpan>[];
  final buf = StringBuffer();
  void flush() {
    if (buf.isEmpty) return;
    out.add(MdSpan(buf.toString()));
    buf.clear();
  }

  var i = 0;
  while (i < s.length) {
    final ch = s[i];
    if (ch == r'\' && i + 1 < s.length && r'\`*_[]()#>-+!'.contains(s[i + 1])) {
      buf.write(s[i + 1]);
      i += _escapeLength;
      continue;
    }
    if (ch == '`') {
      var n = 1;
      while (i + n < s.length && s[i + n] == '`') {
        n++;
      }
      final ticks = '`' * n;
      final close = s.indexOf(ticks, i + n);
      if (close > i + n - 1) {
        flush();
        out.add(MdSpan(s.substring(i + n, close).trim(), code: true));
        i = close + n;
        continue;
      }
    }
    if (ch == '*' && i + 1 < s.length) {
      final strong = s.startsWith('**', i);
      final mark = strong ? '**' : '*';
      final close = s.indexOf(mark, i + mark.length);
      if (close > i + mark.length && s[i + mark.length] != ' ') {
        flush();
        final inner = parseMarkdownInline(s.substring(i + mark.length, close));
        for (final m in inner) {
          out.add(
            MdSpan(
              m.text,
              bold: m.bold || strong,
              italic: m.italic || !strong,
              code: m.code,
              link: m.link,
            ),
          );
        }
        i = close + mark.length;
        continue;
      }
    }
    if (ch == '[') {
      final mid = s.indexOf('](', i + 1);
      final end = mid < 0 ? -1 : s.indexOf(')', mid + 2);
      if (mid > 0 && end > 0) {
        flush();
        final label = s.substring(i + 1, mid);
        final target = s.substring(mid + 2, end).trim();
        for (final m in parseMarkdownInline(label)) {
          out.add(
            MdSpan(
              m.text,
              bold: m.bold,
              italic: m.italic,
              code: m.code,
              link: target,
            ),
          );
        }
        i = end + 1;
        continue;
      }
    }
    buf.write(ch);
    i++;
  }
  flush();
  return out;
}

// ---------------------------------------------------------------- widgets

class _Prose extends StatefulWidget {
  const _Prose({required this.blocks, this.body, this.onLinkTap});

  final List<MdBlock> blocks;
  final TextStyle? body;
  final ValueChanged<String>? onLinkTap;

  @override
  State<_Prose> createState() => _ProseState();
}

class _ProseState extends State<_Prose> {
  /// The block widgets of the last build and what each was made of: an
  /// unchanged one is given again, so of a growing answer only its last block
  /// is built.
  var _made = <(Object, Widget)>[];

  Object _of(MdBlock b) => switch (b) {
    MdParagraph(:final text) => ('p', text),
    MdHeading(:final level, :final text) => ('h', level, text),
    MdQuote(:final text) => ('q', text),
    MdCode(:final code, :final language) => ('c', language, code),
    MdList(:final ordered, :final start, :final items) => (
      'l',
      ordered,
      start,
      items.map((i) => '${i.level} ${i.text}').join('\n'),
    ),
    MdRule() => 'r',
  };

  @override
  Widget build(BuildContext context) {
    final t = context.bb;
    final body = widget.body ?? ts(t.typeScale.body, t.ink);
    final onLinkTap = widget.onLinkTap;
    final children = <Widget>[];
    final made = <(Object, Widget)>[];
    for (final (at, b) in widget.blocks.indexed) {
      if (children.isNotEmpty) children.add(const Gap(Space.md));
      final of = (t, body, onLinkTap, _of(b));
      if (at < _made.length && _made[at].$1 == of) {
        made.add(_made[at]);
        children.add(_made[at].$2);
        continue;
      }
      final block = switch (b) {
        MdParagraph(:final text) => MarkdownText(
          text,
          style: body,
          onLinkTap: onLinkTap,
          paragraph: true,
        ),
        MdHeading(:final level, :final text) => Semantics(
          header: true,
          headingLevel: level,
          child: MarkdownText(
            text,
            style: level <= _headingBodyRank
                ? ts(t.typeScale.h3, t.ink)
                : ts(t.typeScale.body, t.ink, weight: Weight.strong),
            onLinkTap: onLinkTap,
          ),
        ),
        final MdList l => MarkdownList(
          list: l,
          body: body,
          onLinkTap: onLinkTap,
        ),
        MdQuote(:final text) => DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(color: t.thread, width: Stroke.seam),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.only(left: Space.md),
            child: MarkdownText(
              text,
              style: ts(t.typeScale.body, t.muted),
              onLinkTap: onLinkTap,
              paragraph: true,
            ),
          ),
        ),
        MdCode(:final code, :final language) => CodeBlock(
          code,
          language: language,
        ),
        MdRule() => HLine(color: t.seam),
      };
      made.add((of, block));
      children.add(block);
    }
    _made = made;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: children,
    );
  }
}

/// A list of a Markdown text, its markers before its items.
class MarkdownList extends StatelessWidget {
  const MarkdownList({
    super.key,
    required this.list,
    required this.body,
    this.onLinkTap,
  });

  final MdList list;
  final TextStyle body;
  final ValueChanged<String>? onLinkTap;

  @override
  Widget build(BuildContext context) {
    final t = context.bb;
    final style = body;
    final markerStyle = style.copyWith(color: t.faint);
    final counters = List<int>.filled(_listCounterSlots, 0);
    final markers = <String>[];
    final widths = List<double>.filled(_listCounterSlots, 0);
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    double measure(String text) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: markerStyle),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    for (final item in list.items) {
      final marker = list.ordered
          ? '${list.start + counters[item.level]++}.'
          : '•';
      for (var l = item.level + 1; l < counters.length; l++) {
        counters[l] = 0;
      }
      markers.add(marker);
      if (list.ordered) {
        final width = measure(marker);
        if (width > widths[item.level]) widths[item.level] = width;
      }
    }
    final rows = <Widget>[];
    for (final (index, item) in list.items.indexed) {
      final marker = markers[index];
      rows.add(
        Semantics(
          container: true,
          role: SemanticsRole.listItem,
          child: Padding(
            padding: EdgeInsets.only(
              left: Space.xs + item.level * Space.lg,
              top: rows.isEmpty ? 0 : Space.xxs,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: list.ordered
                      ? widths[item.level]
                      : KitSizes.listMarker,
                  child: Text(
                    marker,
                    textAlign: list.ordered
                        ? TextAlign.right
                        : TextAlign.center,
                    style: markerStyle,
                  ),
                ),
                if (list.ordered) const Gap(Space.xxs),
                Expanded(
                  child: MarkdownText(
                    item.text,
                    style: style,
                    onLinkTap: onLinkTap,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.list,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: rows,
      ),
    );
  }
}

/// Inline markdown as one paragraph of rich text.
class MarkdownText extends StatefulWidget {
  const MarkdownText(
    this.text, {
    super.key,
    required this.style,
    this.onLinkTap,
    this.textAlign,
    this.paragraph = false,
    this.onPathTap,
  });

  final String text;
  final TextStyle style;
  final ValueChanged<String>? onLinkTap;
  final TextAlign? textAlign;

  /// Whether [text] is a paragraph of running text, not a heading, a list's
  /// item or a table's cell; the web says so with `<p>`.
  final bool paragraph;
  final void Function(String path, int? line)? onPathTap;

  @override
  State<MarkdownText> createState() => _MarkdownTextState();
}

class _MarkdownTextState extends State<MarkdownText> {
  final List<TapGestureRecognizer> _recognizers = [];

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.bb;
    _disposeRecognizers();
    final base = widget.style;
    final onPathTap =
        widget.onPathTap ?? PathTapScope.maybeOf(context)?.onPathTap;
    final spans = <InlineSpan>[];
    for (final m in parseMarkdownInline(widget.text)) {
      if (m.code) {
        final link = m.link;
        if (link != null) {
          TapGestureRecognizer? recognizer;
          final tap = widget.onLinkTap;
          if (tap != null) {
            recognizer = TapGestureRecognizer()..onTap = () => tap(link);
            _recognizers.add(recognizer);
          }
          spans.add(
            TextSpan(
              text: m.text,
              style: monoStyle(t.typeScale.code, t.codeInk).copyWith(
                color: t.accentInk,
                backgroundColor: t.codeBackground,
                decoration: TextDecoration.underline,
                decorationColor: t.accentInk,
              ),
              recognizer: recognizer,
              semanticsIdentifier: link,
            ),
          );
          continue;
        }
        final path = onPathTap == null ? null : parseFilePath(m.text);
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: path == null
                ? _inlineCode(t, m.text)
                : _PathCode(
                    text: m.text,
                    path: path.$1,
                    line: path.$2,
                    onTap: onPathTap!,
                  ),
          ),
        );
        continue;
      }
      // A bold run keeps the caller's role and takes the scale's bold.
      var style = (m.bold ? base.withWeight(Weight.strong) : base).copyWith(
        fontStyle: m.italic ? FontStyle.italic : null,
      );
      TapGestureRecognizer? recognizer;
      final link = m.link;
      if (link != null) {
        style = style.copyWith(
          color: t.accentInk,
          decoration: TextDecoration.underline,
          decorationColor: t.accentInk,
        );
        final tap = widget.onLinkTap;
        if (tap != null) {
          recognizer = TapGestureRecognizer()..onTap = () => tap(link);
          _recognizers.add(recognizer);
        }
      }
      spans.add(
        TextSpan(
          text: m.text,
          style: style,
          recognizer: recognizer,
          // Where it leads, for tools and for a page made of these widgets.
          semanticsIdentifier: link,
        ),
      );
    }
    return Text.rich(
      TextSpan(children: spans, style: base),
      textAlign: widget.textAlign,
    );
  }

  Widget _inlineCode(BbTheme t, String text) => DecoratedBox(
    decoration: BlockDecoration(
      color: t.codeBackground,
      borderRadius: Radii.uneven(Radii.sm),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.xxs,
        vertical: Space.hair,
      ),
      child: Text(text, style: monoStyle(t.typeScale.code, t.codeInk)),
    ),
  );
}

class _PathCode extends StatefulWidget {
  const _PathCode({
    required this.text,
    required this.path,
    required this.line,
    required this.onTap,
  });

  final String text;
  final String path;
  final int? line;
  final void Function(String path, int? line) onTap;

  @override
  State<_PathCode> createState() => _PathCodeState();
}

class _PathCodeState extends State<_PathCode> {
  final FocusNode _focus = FocusNode(debugLabel: 'file path');
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_focusChanged);
  }

  void _focusChanged() {
    if (!mounted) return;
    setState(() => _focused = _focus.hasFocus);
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.bb;
    final style = monoStyle(t.typeScale.code, t.codeInk);
    return Pressable(
      intent: Run(() => widget.onTap(widget.path, widget.line)),
      control: _PathCode,
      focusNode: _focus,
      linkUrl: Uri(path: widget.path),
      touchTarget: false,
      lift: 0,
      borderRadius: Radii.uneven(Radii.sm),
      hoverColor: kTransparent,
      pressedBackground: kTransparent,
      builder: (context, state) => DecoratedBox(
        decoration: BlockDecoration(
          color: t.codeBackground,
          borderRadius: Radii.uneven(Radii.sm),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.xxs,
            vertical: Space.hair,
          ),
          child: Text(
            widget.text,
            style: state.hovered || _focused
                ? style.copyWith(
                    decoration: TextDecoration.underline,
                    decorationColor: t.codeInk,
                  )
                : style,
          ),
        ),
      ),
    );
  }
}
