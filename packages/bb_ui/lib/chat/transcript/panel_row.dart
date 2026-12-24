// A panel the host shows in the transcript: a block card with the panel's
// title in a header row, then its SurfaceView.
//
// The card never carries ears: ears mark a card that waits for an approval.
// Actions around it turn a SurfaceIntent into the backend call; without a
// handler (or without the panels capability) the intent is disabled, so the
// surface's controls draw disabled.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import '../../chat_model.dart';
import '../../surface/surface_view.dart';
import '../theme/theme.dart';

final IntentAction<SurfaceIntent> _disabledPanelIntent =
    IntentAction<SurfaceIntent>((_, _) {}, enabled: (_) => false);

/// The transcript row for [item].
class PanelCard extends StatelessWidget {
  /// Creates the row. Key the widget by [PanelItem.id] so field drafts
  /// survive an update of the panel.
  const PanelCard(this.item, {super.key, this.onAct});

  /// The panel to draw.
  final PanelItem item;

  /// Called for each control action in the surface. Null disables the
  /// controls.
  final ValueChanged<SurfaceIntent>? onAct;

  @override
  Widget build(BuildContext context) {
    final t = context.bb;
    final act = onAct;
    final card = BlockCard(
      ears: false,
      padding: const EdgeInsets.all(Space.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  item.title,
                  style: tsDisplay(context.type.h3, t.ink),
                ),
              ),
            ],
          ),
          const Gap(Space.md),
          SurfaceView(item.surface, buttonsSaveFields: true),
        ],
      ),
    );
    if (act == null) {
      return Actions(
        actions: {SurfaceIntent: _disabledPanelIntent},
        child: card,
      );
    }
    return Actions(
      actions: {
        SurfaceIntent: IntentAction<SurfaceIntent>((intent, _) => act(intent)),
      },
      child: card,
    );
  }
}
