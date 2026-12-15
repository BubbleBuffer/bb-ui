# Migrating to bb_ui 0.14

0.14 adds APIs for the commands and menus that apps wrote in 0.12 and 0.13.
Nothing is breaking: an app that uses none of the new APIs behaves as before.
The one behaviour change to know about is below, under "Route content sees the
opener's Actions".

## A local command in a few lines: `IntentAction`

A command that only runs a closure needs no Action class. Name the Intent, put
an `IntentAction` in an `Actions` next to the code that owns the state, and
give it an `enabled` guard if the command is sometimes unavailable. The
recipe is in the [0.12 guide](migration-0.12.md#a-local-command).

```dart
class RenameIntent extends ValueIntent {
  const RenameIntent(this.id);
  final String id;
  @override
  List<Object?> get props => [id];
}

Actions(
  actions: {
    RenameIntent: IntentAction<RenameIntent>(
      (intent, context) => startRename(intent.id),
      enabled: (intent) => !locked,
    ),
  },
  child: ...,
)
```

A control whose guard is false draws disabled and does not run the closure.
The guard is asked again whenever the controls below rebuild with the Action,
which an `Actions` built in `build` does on each rebuild.

## Value equality: `ValueIntent`

An Intent with a payload needs `==` and `hashCode`, or tools cannot tell two
of them apart (see the control inventory in [testing](testing.md)). Extend
`ValueIntent` and list the fields in `props`; the class supplies `==`,
`hashCode` and a readable description. Two Intents are equal when they have the
same runtime type and equal `props`.

## `PickIntent`: choose a value from a popover

`PickIntent<T>(value)` closes the popover it is in and completes the
`showPopover` future with `value`. A menu of choices needs no Action:

```dart
final color = await showPopover<Color>(
  context,
  globalRectOf(context),
  (_) => MenuList(
    children: [
      for (final c in colors)
        MenuItem(label: nameOf(c), intent: PickIntent(c)),
    ],
  ),
);
```

An Action for the Intent placed inside the popover answers instead (a disabled
one disables the row, since 0.17), and so does an Action of the same
`PickIntent<T>` type at the opener, which is tried when nothing in the popover
maps it. Sheets and modal
panels do not pop on a `PickIntent`; use `Navigator.pop` there.

## Route content sees the opener's Actions

Controls in the content of `showPopover`, `showModalPanel` and `showSheet`
(and the helpers built on them, such as `showConfirm` and `showPickerSheet`)
now find the Actions that are visible at the `context` you opened the route
from. A route is pushed on the `Navigator`, which is usually above the
`Actions` of the screen that opened it, so until 0.14 every route had to bring
its own `Actions`, or the controls in it stayed disabled.

- Actions inside the route still win, enabled or not: a disabled one inside
  the route disables the control (0.17; before, it fell through to the pick or
  the opener). An Intent that nothing in the route maps is looked up at the
  opener. Actions above the navigator are not inside the route, so a disabled
  one there never blocks the opener's.
- If the opener is no longer mounted (its screen was replaced while the route
  was open), the Intent has no Action: the control is disabled, nothing
  throws.
- The opener's Action runs with the opener's context.
- The lookup happens when the control builds. If the Actions above the opener
  change while the route is open, the control notices at its next rebuild.

The change in behaviour: a control in a route that was disabled because only
the opener's screen answered its Intent is now enabled. Remove the `Actions`
you added to the route only to forward such an Intent. A route you push with
`Navigator.push` yourself can place `RouteOpener(opener: context, child: ...)`
to get the same.

## The `identity-intent` inventory rule

`bb_ui_testing`'s control inventory has a fourth rule, `identity-intent`: it
fails when controls in a view send unequal Intents of one runtime type that
hash by identity. Give those Intents value equality with `ValueIntent`. If an
app's views now report findings, that is the likely cause; the rule is
allowlisted like the others (see [testing](testing.md)).

## Tools

`dart run bb_lints:migrate --dry-run` prints `would change <file>` instead of
`migrated <file>`, because it writes nothing.
