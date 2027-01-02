// The widgets of the scenario nodes that both sides build: the Flutter recorder
// (apps/gallery/test/parity) and the web compiler's parity pages
// (packages/bb_web_trial) compile this one file. A new web part gets its node
// here, and a scenario of its own in scenarios/.
//
// It stands in no package of its own, so the apps that compile it name its
// imports for it.
// ignore_for_file: depend_on_referenced_packages, implementation_imports

import 'package:bb_mascots/src/mascot_hands.dart';
import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/chat/theme/theme.dart';
import 'package:bb_ui/chat/transcript/code_block.dart';
import 'package:bb_ui/chat/transcript/markdown.dart';
import 'package:bb_ui/chat/transcript/messages.dart';
import 'package:bb_ui/chat_model/items.dart';
import 'package:bb_ui/dialogs/dialog_stack.dart';
import 'package:bb_ui/foundation/sliding_mark.dart';
import 'package:bb_ui/layout/fair_column.dart';
import 'package:bb_ui/layout/width_rows.dart';
import 'package:bb_ui/notes.dart';
import 'package:bb_ui/notes/note_page.dart';
import 'package:bb_ui/notes/note_parts.dart' show NoteMark;
import 'package:bb_ui/pages/page_data.dart';
import 'package:bb_ui/pages/page_parts.dart';
import 'package:bb_ui/pages/page_theme.dart';
import 'package:bb_ui/pages/page_text.dart';
import 'package:bb_ui/pages/wiki_parts.dart';
import 'package:flutter/widgets.dart';

typedef Json = Map<String, Object?>;

/// The intent every scenario control sends: a value intent, logged by name.
class ProbeIntent extends ValueIntent {
  const ProbeIntent(this.value);
  final String value;

  @override
  List<Object?> get props => [value];
}

/// What a node needs of the side that builds it.
abstract interface class NodeHost {
  /// Adds a line to the log of the frame being recorded.
  void Function(String line) get log;

  /// The widget of the scenario node [node].
  Widget child(BuildContext context, Object? node);
}

typedef SharedNode = Widget Function(
  BuildContext context,
  Json props,
  NodeHost host,
);

String? _str(Json p, String k) => p[k] as String?;
double? _num(Json p, String k) => (p[k] as num?)?.toDouble();
int? _int(Json p, String k) => (p[k] as num?)?.toInt();
bool _bool(Json p, String k) => p[k] == true;
Key? _key(Json p) =>
    p['key'] == null ? null : ValueKey<String>(p['key']! as String);
Ico? _ico(Json p, String k) =>
    p[k] == null ? null : Ico.values.byName(p[k]! as String);
T _enum<T extends Enum>(List<T> values, Json p, String k, T fallback) =>
    p[k] == null ? fallback : values.byName(p[k]! as String);
List<Json> _list(Json p, String k) =>
    (p[k] as List<Object?>? ?? const []).cast<Json>();
List<String> _strings(Json p, String k) =>
    (p[k] as List<Object?>? ?? const []).cast<String>();

Color? _color(BuildContext context, Json p, String k) {
  final c = context.colors;
  return switch (p[k]) {
    null => null,
    'accent' => c.accent,
    'bgSecondary' => c.bgSecondary,
    'bgTertiary' => c.bgTertiary,
    'bgElevated' => c.bgElevated,
    'textPrimary' => c.textPrimary,
    'textSecondary' => c.textSecondary,
    'iconPrimary' => c.iconPrimary,
    'iconSecondary' => c.iconSecondary,
    'edge' => c.edge,
    'okBg' => c.okBg,
    'dangerBg' => c.dangerBg,
    final other => throw UnsupportedError('No parity colour $other'),
  };
}

double? _radius(Json p) => _num(p, 'radius');

Widget? _child(BuildContext c, Json p, String k, NodeHost host) =>
    p[k] == null ? null : host.child(c, p[k]);

List<Widget> _children(BuildContext c, Json p, NodeHost host) => [
  for (final n in (p['children'] as List<Object?>? ?? const []))
    host.child(c, n),
];

ValueChanged<T>? _logged<T>(NodeHost host, Json p, String name) =>
    _bool(p, name) ? (v) => host.log('$name $v') : null;

Widget _words(BuildContext c, String text) =>
    Text(text, style: ts(c.type.ui, c.colors.textPrimary));

/// The words of a transcript part, in the chat theme of the page's brightness.
Widget _chat(
  BuildContext context,
  Widget Function(BuildContext context) builder,
) => BbThemeScope(
  brightness: context.colors.dark ? Brightness.dark : Brightness.light,
  density: AppTheme.of(context).density,
  child: Builder(builder: builder),
);

/// A note's blocks from the node's `blocks`, their images from the assets.
Widget _noteBlocks(Json p) =>
    NoteBlocks(Note.fromJson(p).blocks, imageOf: AssetImage.new);

final Map<String, SharedNode> sharedNodes = {
  // A note. The parts of its blocks are shown by blocks that make them.
  'NoteText': (c, p, host) => NoteText(
    Note.fromJson({
      'blocks': [p],
    }).blocks.single.spans,
    style: ts(c.type.body, c.colors.textPrimary),
    onLinkTap: _logged<String>(host, p, 'onLinkTap'),
  ),
  'NoteList': (c, p, host) => _noteBlocks(p),
  'NoteRow': (c, p, host) => _noteBlocks(p),
  'NoteToggle': (c, p, host) => _noteBlocks(p),
  'NoteCode': (c, p, host) => _noteBlocks(p),
  'NoteTableView': (c, p, host) => _noteBlocks(p),
  'NoteColumns': (c, p, host) => _noteBlocks(p),
  'NoteImage': (c, p, host) => _noteBlocks(p),
  'NoteTocLink': (c, p, host) => _noteBlocks(p),
  'NoteSheet': (c, p, host) => NoteSheet(
    above: p['above'] == null
        ? null
        : Text(
            p['above'] as String,
            style: ts(c.type.uiSmall, c.colors.textSecondary),
          ),
    child: _noteBlocks(p),
  ),
  'NoteMark': (c, p, host) =>
      NoteMark(p['url'] as String, image: AssetImage(p['url'] as String)),
  'NoteDesk': (c, p, host) => NoteDesk(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      mainAxisSize: MainAxisSize.min,
      children: [
        NoteSheet(child: _noteBlocks(p)),
        _words(c, 'Shared from Scratch'),
      ],
    ),
  ),
  // Layout only.
  'Text': (c, p, host) => _words(c, _str(p, 'text')!),
  'Box': (c, p, host) => SizedBox(
    width: _num(p, 'width'),
    height: _num(p, 'height'),
    child: switch (_num(p, 'padding')) {
      null => _child(c, p, 'child', host),
      final padding => Padding(
        padding: EdgeInsets.all(padding),
        child: _child(c, p, 'child', host),
      ),
    },
  ),
  'Scroll': (c, p, host) =>
      SingleChildScrollView(primary: false, child: _child(c, p, 'child', host)),
  'TouchArea': (c, p, host) => TouchArea(
    minHeight: _num(p, 'minHeight')!,
    minWidth: _num(p, 'minWidth') ?? 0,
    reach: _bool(p, 'reach'),
    inset: _num(p, 'inset') ?? 0,
    child: _child(c, p, 'child', host),
  ),
  'ProgressBar': (c, p, host) => ProgressBar(
    value: _num(p, 'value'),
    semanticLabel: _str(p, 'semanticLabel'),
    color: _color(c, p, 'color'),
  ),
  'SlidingMark': (c, p, host) => const _Marked(),
  // The theme of a page people read, which a page puts around its parts.
  'Page': (c, p, host) =>
      PageTheme(child: Builder(builder: (c) => host.child(c, p['child']))),
  'Column': (c, p, host) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: _num(p, 'gap') ?? 0,
    children: _children(c, p, host),
  ),
  'Row': (c, p, host) => Row(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: _num(p, 'gap') ?? 0,
    children: _children(c, p, host),
  ),
  'Fill': (c, p, host) => ColoredBox(
    color: _color(c, p, 'color') ?? c.colors.bgTertiary,
    child: SizedBox(
      width: _num(p, 'width'),
      height: _num(p, 'height'),
      child: _child(c, p, 'child', host),
    ),
  ),

  // The parts, one each.
  'AnchoredList': (c, p, host) => _Anchored(p, host),
  'AppTheme': (c, p, host) => AppTheme.profile(
    profile: _str(p, 'profile') == 'pawth'
        ? ThemeProfile.pawth
        : ThemeProfile.standard,
    dark: _bool(p, 'dark'),
    density: AppTheme.of(c).density,
    child: Builder(
      builder: (c) => ColoredBox(
        color: c.colors.bgPrimary,
        child: Padding(
          padding: const EdgeInsets.all(Space.md),
          child: host.child(c, p['child']),
        ),
      ),
    ),
  ),
  'BbSlider': (c, p, host) => _Slider(p, host),
  'BlockCard': (c, p, host) => BlockCard(
    key: _key(p),
    tone: _enum(Tone.values, p, 'tone', Tone.neutral),
    depth: _num(p, 'depth') ?? Blocks.cardDepth,
    color: _color(c, p, 'color'),
    borderRadius: _radius(p) == null
        ? null
        : BorderRadius.circular(_radius(p)!),
    padding: _num(p, 'padding') == null
        ? null
        : EdgeInsets.all(_num(p, 'padding')!),
    width: _num(p, 'width'),
    child: host.child(c, p['child']),
  ),
  'BlockClip': (c, p, host) => BlockClip(
    borderRadius: BorderRadius.circular(_radius(p) ?? Radii.lg),
    clipBehavior: _bool(p, 'unclipped') ? Clip.none : Clip.antiAlias,
    child: host.child(c, p['child']),
  ),
  'BlockDecoration': (c, p, host) => Container(
    width: _num(p, 'width'),
    height: _num(p, 'height'),
    decoration: BlockDecoration(
      color: _color(c, p, 'color'),
      shape: _enum(BoxShape.values, p, 'shape', BoxShape.rectangle),
      borderRadius: _radius(p) == null
          ? null
          : BorderRadius.circular(_radius(p)!),
      border: p['border'] == null
          ? null
          : Border.all(color: c.colors.edge, width: _num(p, 'border')!),
      boxShadow: _bool(p, 'shadow') ? c.colors.shadow : null,
      depth: _num(p, 'depth') ?? 0,
      side: _color(c, p, 'side'),
      press: p['press'] == null
          ? null
          : AlwaysStoppedAnimation(_num(p, 'press')!),
    ),
    child: _child(c, p, 'child', host),
  ),
  'CodeBlock': (c, p, host) => _chat(
    c,
    (c) => CodeBlock(_str(p, 'code')!, language: _str(p, 'language')),
  ),
  'DialogButtons': (c, p, host) => DialogButtons(
    row: _enum(DialogRow.values, p, 'row', DialogRow.end),
    leading: _child(c, p, 'leading', host),
    children: _children(c, p, host),
  ),
  'DialogStack': (c, p, host) => DialogStack(
    head: host.child(c, p['head']),
    body: host.child(c, p['body']),
    foot: host.child(c, p['foot']),
  ),
  'Gap': (c, p, host) => Gap(_num(p, 'extent')!),
  'FairColumn': (c, p, host) => FairColumn(
    gap: _num(p, 'gap') ?? Space.sm,
    least: _num(p, 'least') ?? 0,
    weights: switch (p['weights']) {
      null => null,
      _ => _strings(p, 'weights').map(int.parse).toList(),
    },
    children: _children(c, p, host),
  ),
  'Icon20': (c, p, host) => Icon20(
    _ico(p, 'icon')!,
    size: _enum(IconSize.values, p, 'size', IconSize.lg),
    color: _color(c, p, 'color') ?? c.colors.iconPrimary,
    filled: _bool(p, 'filled'),
    mono: _bool(p, 'mono'),
  ),
  'MarkdownList': (c, p, host) => _chat(
    c,
    (c) => MarkdownList(
      list: MdList(
        ordered: _bool(p, 'ordered'),
        start: _int(p, 'start') ?? 1,
        items: [
          for (final i in (p['items']! as List<Object?>).cast<List<Object?>>())
            MdListItem((i[0]! as num).toInt(), i[1]! as String),
        ],
      ),
      body: ts(c.bb.typeScale.body, c.bb.ink),
      onLinkTap: _logged<String>(host, p, 'onLinkTap'),
    ),
  ),
  'MarkdownText': (c, p, host) => _chat(
    c,
    (c) => MarkdownText(
      _str(p, 'text')!,
      style: ts(c.bb.typeScale.body, c.bb.ink),
      onLinkTap: _logged<String>(host, p, 'onLinkTap'),
      textAlign: p['align'] == null
          ? null
          : TextAlign.values.byName(_str(p, 'align')!),
      paragraph: _bool(p, 'paragraph'),
    ),
  ),
  'MascotHands': (c, p, host) => MascotHands(
    onCat: () => !_bool(p, 'beside'),
    onTap: () => host.log('onTap'),
    onHold: () => host.log('onHold'),
    onStroke: () => host.log('onStroke'),
    onLetGo: () => host.log('onLetGo'),
    child: host.child(c, p['child']),
  ),
  'MobileNavigationGesture': (c, p, host) => MobileNavigationGesture(
    onUpdate: (_) => host.log('onUpdate'),
    onEnd: (_) => host.log('onEnd'),
    child: host.child(c, p['child']),
  ),
  'Overhang': (c, p, host) => Overhang(
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        host.child(c, p['child']),
        Positioned(
          top: -(_num(p, 'lift') ?? Space.md),
          right: Space.sm,
          child: host.child(c, p['above']),
        ),
      ],
    ),
  ),
  'PageShot': (c, p, host) => SizedBox(
    width: _num(p, 'width'),
    height: _num(p, 'height'),
    child: PageShot(
      PagePicture(
        AssetImage(_str(p, 'picture')!),
        dark: p['dark'] == null ? null : AssetImage(_str(p, 'dark')!),
        size: Size(_num(p, 'pictureWidth')!, _num(p, 'pictureHeight')!),
      ),
      _str(p, 'alt')!,
      alignment: _bool(p, 'top') ? Alignment.topCenter : Alignment.center,
    ),
  ),
  // A page's words are set in the chat theme.
  'PageTableBlock': (c, p, host) => _chat(
    c,
    (c) => PageTableBlock(
      PageTable(
        header: _strings(p, 'header'),
        rows: [
          for (final row in p['rows']! as List<Object?>)
            (row! as List<Object?>).cast<String>(),
        ],
        align: [
          for (final a in _strings(p, 'align'))
            PageColumnAlign.values.byName(a),
        ],
      ),
      compact: _bool(p, 'compact'),
      onLinkTap: _logged<String>(host, p, 'onLinkTap'),
    ),
  ),
  'Pressable': (c, p, host) {
    final border = _bool(p, 'border')
        ? Border.all(color: c.colors.edge, width: Stroke.regular)
        : null;
    return Pressable(
      key: _key(p),
      intent: ProbeIntent(_str(p, 'intent')!),
      control: Pressable,
      controlKey: _key(p),
      semanticLabel: _str(p, 'semanticLabel'),
      tooltip: _str(p, 'tooltip'),
      isValue: true,
      selected: _bool(p, 'selected'),
      link: _bool(p, 'link'),
      selectable: _bool(p, 'selectable'),
      expanded: p['expanded'] as bool?,
      toggled: p['toggled'] as bool?,
      checked: p['checked'] as bool?,
      oneOfMany: _bool(p, 'oneOfMany'),
      linkUrl: p['url'] == null ? null : Uri.parse(_str(p, 'url')!),
      busy: _bool(p, 'busy'),
      enabled: p['enabled'] != false,
      touchTarget: p['touchTarget'] != false,
      wideTarget: p['wideTarget'] != false,
      reachTarget: _bool(p, 'reachTarget'),
      radius: _radius(p) ?? Radii.md,
      padding: EdgeInsets.all(_num(p, 'padding') ?? Space.sm),
      background: _color(c, p, 'background'),
      border: border,
      depth: _num(p, 'depth') ?? 0,
      builder: (c, state) => _words(c, _str(p, 'label')!),
    );
  },
  'ScrollSpy': (c, p, host) => _Spy(p),
  'SelectButton': (c, p, host) => SelectButton<String>(
    key: _key(p),
    value: _str(p, 'value'),
    options: _strings(p, 'options'),
    labelOf: (o) => o,
    intent: (v) => ProbeIntent('${_str(p, 'intent')!}:$v'),
    title: _str(p, 'title'),
    placeholder: _str(p, 'placeholder') ?? '',
    menuHeader: _str(p, 'menuHeader'),
    detailOf: _bool(p, 'details') ? (o) => 'About $o' : null,
    size: p['size'] == null
        ? null
        : ControlSize.values.byName(_str(p, 'size')!),
  ),
  'Spinner': (c, p, host) => Spinner(
    size: _enum(IconSize.values, p, 'size', IconSize.sm),
    color: _color(c, p, 'color'),
  ),
  'TreeRow': (c, p, host) => TreeRow(
    key: _key(p),
    label: _str(p, 'label')!,
    depth: _int(p, 'depth') ?? 0,
    expanded: p['expanded'] as bool?,
    onToggleExpanded: p['expanded'] == null
        ? null
        : () => host.log('toggle ${_str(p, 'label')}'),
    icon: _ico(p, 'icon'),
    leading: _child(c, p, 'leading', host),
    selected: _bool(p, 'selected'),
    intent: p['intent'] == null
        ? null
        : (press) => ProbeIntent(_str(p, 'intent')!),
    chevronKey: p['chevronKey'] == null
        ? null
        : ValueKey<String>(_str(p, 'chevronKey')!),
    semanticLabel: _str(p, 'semanticLabel'),
    linkUrl: p['url'] == null ? null : Uri.parse(_str(p, 'url')!),
    maxLines: _int(p, 'maxLines') ?? 1,
  ),
  'UserBubble': (c, p, host) => _chat(
    c,
    (c) => UserBubble(UserMessage(id: 'message', text: _str(p, 'text')!)),
  ),
  'WidthRows': (c, p, host) => WidthRows(
    plan: _Plan(
      (p['children']! as List<Object?>).length,
      _num(p, 'room')!,
      _strings(p, 'shares').map(int.parse).toList(),
    ),
    gap: _num(p, 'gap') ?? Space.md,
    runGap: _num(p, 'runGap') ?? Space.sm,
    level: _bool(p, 'level'),
    children: _children(c, p, host),
  ),
  'WikiColumns': (c, p, host) => WikiColumns(
    name: _str(p, 'name')!,
    compact: _bool(p, 'compact'),
    pages: (c) => host.child(c, p['pages']),
    page: (c, opener) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [?opener, host.child(c, p['page'])],
    ),
    contents: _child(c, p, 'contents', host),
    onPanel: (open) {},
    resolve: (link) => Uri(fragment: link),
  ),
  'WikiPageList': (c, p, host) => _Wiki(p),

  // Others a scenario of a part needs, and parts with a scenario of old.
  'Toggle': (c, p, host) => Toggle(
    key: _key(p),
    value: _bool(p, 'value'),
    label: _str(p, 'label'),
    semanticLabel: _str(p, 'semanticLabel'),
    pending: _bool(p, 'pending'),
    intent: (v) => ProbeIntent('${_str(p, 'intent')!}:$v'),
  ),
  'MenuItem': (c, p, host) => MenuItem(
    key: _key(p),
    label: _str(p, 'label')!,
    detail: _str(p, 'detail'),
    intent: ProbeIntent(_str(p, 'intent')!),
    icon: _ico(p, 'icon'),
    leading: _child(c, p, 'leading', host),
    trailing: _child(c, p, 'trailing', host),
    selected: _bool(p, 'selected'),
    danger: _bool(p, 'danger'),
    onHover: _bool(p, 'onHover') ? () => host.log('onHover') : null,
    firstLine: _bool(p, 'firstLine'),
    enabled: p['enabled'] != false,
    closesMenu: _bool(p, 'closesMenu'),
  ),
  'FieldFrame': (c, p, host) => FieldFrame(
    key: _key(p),
    height: _num(p, 'height'),
    padding: EdgeInsets.symmetric(horizontal: _num(p, 'padding') ?? Space.sm),
    child: host.child(c, p['child']),
  ),
  'PlainField': (c, p, host) => _Field(p, host),
};

/// A field that owns its controller and focus.
/// Three choices with the kit's mark behind the chosen one.
class _Marked extends StatefulWidget {
  const _Marked();
  @override
  State<_Marked> createState() => _MarkedState();
}

class _MarkedState extends State<_Marked> {
  var _index = 0;

  @override
  Widget build(BuildContext context) => SlidingMark(
    index: _index,
    count: 3,
    decoration: BoxDecoration(color: context.colors.bgPressed),
    builder: (context, keys) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, name) in ['One', 'Two', 'Three'].indexed)
          KeyedSubtree(
            key: keys[i],
            child: Pressable(
              intent: Run(() => setState(() => _index = i)),
              semanticLabel: name,
              control: SlidingMark,
              padding: const EdgeInsets.all(Space.sm),
              builder: (context, state) => _words(context, name),
            ),
          ),
      ],
    ),
  );
}

class _Field extends StatefulWidget {
  const _Field(this.props, this.host);
  final Json props;
  final NodeHost host;

  @override
  State<_Field> createState() => _FieldState();
}

class _FieldState extends State<_Field> {
  late final _controller = TextEditingController(
    text: _str(widget.props, 'text'),
  );
  final _focus = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.props;
    final role = switch (p['style']) {
      'h3' => context.type.h3,
      null || 'ui' => context.type.ui,
      final other => throw UnsupportedError('No parity style $other'),
    };
    return PlainField(
      key: _key(p),
      controller: _controller,
      focusNode: _focus,
      style: ts(role, context.colors.textPrimary),
      placeholder: _str(p, 'placeholder') ?? '',
      onChanged: _logged<String>(widget.host, p, 'onChanged'),
      onSubmitted: _logged<String>(widget.host, p, 'onSubmitted'),
      autofocus: _bool(p, 'autofocus'),
      semanticLabel: _str(p, 'semanticLabel'),
      leading: _ico(p, 'leading'),
      minLines: _int(p, 'minLines'),
      maxLines: _int(p, 'maxLines') ?? 1,
      readOnly: _bool(p, 'readOnly'),
    );
  }
}

/// A slider that keeps the value it is let go at.
class _Slider extends StatefulWidget {
  const _Slider(this.props, this.host);
  final Json props;
  final NodeHost host;

  @override
  State<_Slider> createState() => _SliderState();
}

class _SliderState extends State<_Slider> {
  late double _value = _num(widget.props, 'value')!;

  @override
  Widget build(BuildContext context) {
    final p = widget.props;
    // One nothing can be done with.
    final still = _bool(p, 'still');
    final intent = still ? null : _str(p, 'intent');
    return BbSlider(
      key: _key(p),
      value: _value,
      min: _num(p, 'min') ?? 0,
      max: _num(p, 'max') ?? 1,
      divisions: _int(p, 'divisions'),
      semanticLabel: _str(p, 'semanticLabel'),
      intent: intent == null
          ? null
          : (v) => ProbeIntent('$intent:${v.toStringAsFixed(2)}'),
      onChangeEnd: still
          ? null
          : (v) {
              widget.host.log('onChangeEnd ${v.toStringAsFixed(2)}');
              setState(() => _value = v);
            },
    );
  }
}

/// A list that may start at its end.
class _Anchored extends StatefulWidget {
  const _Anchored(this.props, this.host);
  final Json props;
  final NodeHost host;

  @override
  State<_Anchored> createState() => _AnchoredState();
}

class _AnchoredState extends State<_Anchored> {
  final _controller = AnchoredListController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.props;
    return AnchoredList(
      controller: _controller,
      itemCount: _int(p, 'count')!,
      keyOf: (i) => 'row-$i',
      following: _bool(p, 'following'),
      padding: EdgeInsets.all(_num(p, 'padding') ?? 0),
      itemBuilder: (context, i) => Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.xs),
        child: _words(context, 'Row ${i + 1}'),
      ),
    );
  }
}

/// The contents of a page beside the page itself, which scrolls in a box.
class _Spy extends StatefulWidget {
  const _Spy(this.props);
  final Json props;

  @override
  State<_Spy> createState() => _SpyState();
}

class _SpyState extends State<_Spy> {
  late final _headings = [
    for (final label in _strings(widget.props, 'parts')) PageHeading(label),
  ];

  @override
  void dispose() {
    for (final heading in _headings) {
      heading.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      ScrollSpy(
        _headings,
        builder: (heading, current, go) => TextLink.action(
          heading.label,
          intent: Run(go),
          style: ts(
            context.type.ui,
            current ? context.colors.textPrimary : context.colors.textSecondary,
          ),
          quiet: true,
          selected: current,
        ),
      ),
      SizedBox(
        height: _num(widget.props, 'height'),
        width: _num(widget.props, 'width'),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final heading in _headings)
                KeyedSubtree(
                  key: heading.key,
                  child: SizedBox(
                    height: _num(widget.props, 'part'),
                    child: Semantics(
                      header: true,
                      headingLevel: 2,
                      child: _words(context, heading.label),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ],
  );
}

/// Rows of all the children where there is [room], else one child a row.
class _Plan extends RowPlan {
  const _Plan(this.count, this.room, this.shares);
  final int count;
  final double room;
  final List<int> shares;

  @override
  List<List<int>> rows(double width) => width >= room
      ? [
          [for (var i = 0; i < count; i++) i],
        ]
      : [
          for (var i = 0; i < count; i++) [i],
        ];

  @override
  int share(int child) => child < shares.length ? shares[child] : 1;
}

/// A list of pages whose folders open and close.
class _Wiki extends StatefulWidget {
  const _Wiki(this.props);
  final Json props;

  @override
  State<_Wiki> createState() => _WikiState();
}

class _WikiState extends State<_Wiki> {
  late final Set<String> _open = _strings(widget.props, 'open').toSet();

  static List<WikiEntry> _entries(List<Json> list) => [
    for (final e in list)
      WikiEntry(
        title: _str(e, 'title')!,
        menu: _str(e, 'menu'),
        url: e['url'] == null ? null : Uri.parse(_str(e, 'url')!),
        children: _entries(_list(e, 'children')),
      ),
  ];

  @override
  Widget build(BuildContext context) => WikiPageList(
    entries: _entries(_list(widget.props, 'entries')),
    name: _str(widget.props, 'name')!,
    open: _open,
    selected: (entry) => entry.title == _str(widget.props, 'selected'),
    onSelect: (entry) {},
    onToggle: (key) => setState(() => _open.remove(key) || _open.add(key)),
  );
}
