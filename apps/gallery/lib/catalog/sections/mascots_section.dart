import 'package:bb_mascots/bb_mascots.dart';
import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import '../catalog_model.dart';
import '../catalog_tokens.dart';

/// A mascot to play with. It is still at first, so that a picture of it is
/// always the same.
class _Cat extends StatefulWidget {
  const _Cat();

  @override
  State<_Cat> createState() => _CatState();
}

class _CatState extends State<_Cat> {
  final _controller = MascotController();
  var _pose = MascotPose.sitting;
  var _facing = MascotFacing.left;
  bool _moves = false;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    spacing: Space.md,
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: Chrome.mascotReach),
        child: _Still(
          still: !_moves,
          child: MascotView(
            pose: _pose,
            facing: _facing,
            size: Chrome.artHeight,
            controller: _controller,
            followPointer: true,
            semanticLabel: 'The cat of this theme',
          ),
        ),
      ),
      Wrap(
        spacing: Space.sm,
        runSpacing: Space.sm,
        children: [
          for (final pose in MascotPose.values)
            Button.secondary(
              label: pose.name,
              intent: Run(() => setState(() => _pose = pose)),
            ),
          Button.secondary(label: 'trick', intent: Run(_controller.trick)),
          Button.secondary(label: 'happy', intent: Run(_controller.happy)),
        ],
      ),
      Toggle(
        value: _facing == MascotFacing.right,
        label: 'Faces right',
        intent: (value) => Run(
          () => setState(
            () => _facing = value ? MascotFacing.right : MascotFacing.left,
          ),
        ),
      ),
      Toggle(
        value: _moves,
        label: 'Moves',
        intent: (value) => Run(() => setState(() => _moves = value)),
      ),
    ],
  );
}

/// Shows what is in it as it is with less motion.
class _Still extends StatelessWidget {
  const _Still({this.still = true, required this.child});

  final bool still;
  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: MediaQuery.of(context)
        .copyWith(disableAnimations: still || Motion.of(context).reduced),
    child: child,
  );
}

final mascotsSection = CatalogSection('mascots', 'Mascots', [
  CatalogEntry(
    'MascotView',
    also: const ['MascotHands'],
    (context, _) => Examples([
      const Example('The one that fits the theme', _Cat()),
      for (final mascot in Mascot.values)
        Example(
          mascot.name,
          _Still(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Chrome.mascotReach,
              ),
              child: Wrap(
                spacing: Chrome.mascotGap,
                runSpacing: Space.xl,
                children: [
                  for (final pose in MascotPose.values)
                    MascotView(
                      mascot: mascot,
                      pose: pose,
                      facing: pose == MascotPose.walking
                          ? MascotFacing.right
                          : MascotFacing.left,
                      size: Chrome.artHeight,
                      interactive: false,
                    ),
                ],
              ),
            ),
          ),
        ),
    ]),
    summary:
        'Bubbles or Baron in a pose. They answer a tap, can be petted and do '
        'a trick.',
  ),
]);
