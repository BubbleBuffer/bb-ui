// A link in the text style of what is around it.

import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../foundation/pressable.dart';
import '../tokens.dart';

/// A link that reads as text: [label] in [style], underlined, and a link with
/// its address to a screen reader.
///
/// A tap sends an [OpenLinkIntent] with [uri], or [intent] when one is given.
/// Without an Action for it the link is still readable text and does nothing.
///
/// ```dart
/// TextLink('Repository', uri: Uri.parse('https://example.com'), style: body)
/// ```
class TextLink extends StatelessWidget {
  const TextLink(
    this.label, {
    super.key,
    required Uri this.uri,
    required this.style,
    this.intent,
    this.quiet = false,
    this.selected = false,
    this.focusNode,
  });

  /// A word in a text that does something here: a button that looks like the
  /// text around it.
  const TextLink.action(
    this.label, {
    super.key,
    required Intent this.intent,
    required this.style,
    this.quiet = false,
    this.selected = false,
    this.focusNode,
  }) : uri = null;

  final String label;

  /// Where it leads; null for a word that does something here.
  final Uri? uri;

  /// The style of the text; its colour also draws the line of a [quiet] one.
  final TextStyle style;

  /// What a tap does instead of sending an [OpenLinkIntent].
  final Intent? intent;

  /// Shows the line only under the pointer, for a name that is plainly a link
  /// by where it stands: in a navigation, or the title of a card.
  final bool quiet;

  /// Whether this is the current link of a set, such as the section being
  /// read in a page's contents.
  final bool selected;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final clear = c.bgHover.withValues(alpha: 0);
    return Pressable(
      intent: intent ?? OpenLinkIntent(uri!),
      control: runtimeType,
      controlKey: key,
      label: label,
      linkUrl: uri,
      link: uri == null,
      selected: selected,
      focusNode: focusNode,
      reachTarget: true,
      borderRadius: context.shape.ctl,
      hoverColor: clear,
      pressedBackground: clear,
      lift: 0,
      builder: (context, state) => Text(
        label,
        style: style.copyWith(
          decoration: quiet && !state.hovered && !state.focused
              ? TextDecoration.none
              : TextDecoration.underline,
          decorationColor: quiet ? style.color : c.accent,
          decorationThickness: Stroke.bold,
        ),
      ),
    );
  }
}
