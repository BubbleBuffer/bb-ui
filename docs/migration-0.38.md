# Moving to 0.38

One name for each control and one meaning for each colour name. The migrate tool
does nearly all of it. Run it while the app still resolves against 0.37, from
`packages/bb_lints` in a checkout of 0.38:

```sh
dart run bb_lints:migrate /path/to/app --only controls
```

Then raise the version, run `dart analyze`, and look for `TODO(bb_ui 0.38)`: the
tool leaves one where it cannot decide.

## Controls

| Gone | Now |
|---|---|
| `PrimaryButton(…)` | `Button.primary(…)` |
| `SecondaryButton(…)`, `OutlineButton(…)` | `Button.secondary(…)`; with `danger: true` `Button.danger(…)` |
| `TextBtn('Share', …)` | `Button.quiet(label: 'Share', …)` |
| `IconBtn(Ico.plus, …)` | `Button.icon(Ico.plus, …)` |
| `DialogButton(…)` | `Button.secondary(expand: true, …)` |
| `DialogButton(filled: true, …)` | `Button.primary(expand: true, …)`; with a `color` `Button.destructive(…)` |
| `DialogButton(height: 44)` | `size: ControlSize.xl` |
| `SettingsField(…)` | `Field(…)` |
| `ObscuredField(…)` | `Field(obscured: true, placeholder: 'Passphrase', …)` |
| `markAs` and `controlKey` on `Button` | gone; a button is a `Button` to the control inventory |

What looks different, where the call gave no size:

| Was | Height with a pointer | Height by touch |
|---|---|---|
| `PrimaryButton`, `SecondaryButton` | 36, was 44 | 48, was 44 |
| `OutlineButton` | 36, was 32 | 48, was 32 |
| `DialogButton`, `SettingsField` | 36, was 32 | 48, was 44 |
| `TextBtn`, `IconBtn` | 28, as before | 28, as before |
| `ObscuredField` | 36, as before | 48, was 44 |

By touch every button also takes taps at the full target height. A filled or
outlined one takes up that room; `touchTarget: false` gives a dense row its old
height back. The area of a quiet or icon-only one takes no room.

`StacksCheckbox` and `SelectButton` take up that height by touch as well. Remove
padding an app put around them for the finger.

A finder such as `find.byType(IconBtn)` becomes `find.byType(Button)`, which can
match more. Look a button up by its key, label or intent instead.

A small control in the chat no longer has the identifier `LocalIntent`. A test
that looks one up by it uses the control's label or key.

## Colours

`accentInk` was ink on an accent fill in `AppColors` and accent-coloured text in
`BbTheme`. Now a name means the same in both.

| `AppColors` had | Now |
|---|---|
| `accentText` | `accentInk` |
| `accentInk` | `onAccent` |
| `seam`, `shadowSmall` | `shadow` |
| `seamHover`, `shadowMenu` | `shadowHover` |
| `stack` | `shadowStack` |
| `rail`, `rail2`, `railInk`, `railMuted`, `railLine` | `darkRail`, `darkRail2`, `darkRailInk`, `darkRailMuted`, `darkRailLine` |

No colour changed its value, and `BbTheme` keeps its names. The first two rows
swap a name, so don't rename them by hand: old code that says `accentInk` still
compiles and draws the wrong colour. The tool looks at the whole project before
it swaps, does nothing in a project that was moved, and asks for
`--accent-ink old` or `--accent-ink new` when the names in use do not tell.

The palette, `colors.palette`, keeps the design system's names: there
`accentText` is still the text and `accentInk` the ink on a fill.

In the web kit the same roles are renamed: `--bb-accent-text` is
`--bb-accent-ink`, `--bb-accent-ink` is `--bb-on-accent`, `--bb-seam`,
`--bb-seam-hover` and `--bb-stack` are `--bb-shadow`, `--bb-shadow-hover` and
`--bb-shadow-stack`, and `--bb-rail…` is `--bb-dark-rail…`. A `color` prop takes
the new role names.
