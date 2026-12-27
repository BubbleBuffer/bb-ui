# bb_mascots

Bubbles and Baron, the house cats. Bubbles keeps a light theme company and Baron
a dark one, unless the app picks one.

```dart
import 'package:bb_mascots/bb_mascots.dart';

final cat = MascotController();

MascotView(
  size: 160,
  pose: isIdle ? MascotPose.asleep : MascotPose.sitting,
  controller: cat,
  followPointer: true, // its eyes, for a mouse or a pen
  named: true, // a screen reader says who it is
)

cat.trick(); // once; it sits up for it and goes back to its pose
cat.happy(); // the same, shorter
```

The same for a web page, from the [web kit](../bb_web/README.md#bubbles-and-baron):

```ts
import { createMascot } from 'bb-web/mascots';

const cat = createMascot(host, { follow: true });
cat.pose = 'asleep';
await cat.walkTo(320);
```

- **Poses**: `sitting`, `drowsy`, `asleep`, `peeking`, `hidden`, `thinking`,
  `confused`, `waving`, `standing` and `walking`. The last two take a `facing`.
  `thinking` can stand in for a loading animation. A mascot finds its own way
  from any pose to any other, and each has the loop that belongs to it.
- **Touch**: a tap makes it react, holding it pets it until the hand is gone, and
  its tail and ears wobble. A mascot that sleeps wakes up first, and all of them
  go back to their pose. `interactive: false` turns this off; `onTap` adds the
  app's own answer to a tap.
- **Its name**: `named: true` has a screen reader say the name of the cat shown,
  also when the theme picks it. `semanticLabel` says something else instead.
  Without either it is decoration. `Mascot.label` is the name itself.
- **The edge** it sits on is 7 of its 200 units above the bottom of its box. Put
  the top of a panel there for one that peeks. From the side it reaches over a third
  of its size further to both sides.
- **Walking** is on the spot. Moving it along is up to the app: it covers 73 of
  its 200 units a second.
- **Less motion**: it changes pose at once and is still otherwise.

It needs the theme of `bb_ui` (`AppTheme`) above it.

## Pinning

It is built on `bb_ui` by path, which pub reads as the commit and not as the tag
an app names. An app that pins by tag therefore overrides `bb_ui` with the pin it
already has; one that pins both by the full commit hash does not need to.

```yaml
dependencies:
  bb_mascots:
    git:
      url: https://github.com/BubbleBuffer/bb-ui
      ref: v0.45.0
      path: packages/bb_mascots
dependency_overrides:
  bb_ui:
    git:
      url: https://github.com/BubbleBuffer/bb-ui
      ref: v0.45.0
      path: packages/bb_ui
```

## A new pose

Add its state and loop to both files in `lib/art`, a line to `MascotPose` in
`lib/src/mascot.dart` and the same line to `poses` in the web kit's `mascots.ts`,
then run `scripts/sync-shared-sources.sh`.
