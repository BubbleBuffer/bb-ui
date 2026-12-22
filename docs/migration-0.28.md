# Moving to 0.28

The kit draws only its own icons. An app that names icons through `Ico` needs
no change, but every icon looks different, so its pictures change.

| Before | Now |
|---|---|
| `Icon20(icon, stroke: ...)` | drop `stroke`; an icon has one line weight |
| `LucideIcon(data, size: 16, ...)` | `Icon20(Ico.name, size: IconSize.sm, ...)` |
| `LucideIcon(..., fill: lucideStarFill)` | `Icon20(Ico.star, ..., filled: true)` |
| `paintLucide(canvas, data, rect, color)` | `paintIco(canvas, Ico.name, rect, color)` |
| `icoGlyphs`, `LucideGlyph`, `lucideWeight` | the `Ico` itself |
| `WorkspaceKind(icon: WorkspaceIcons.globe)` | `WorkspaceKind(icon: Ico.globe)` |
| `ChatHeader` menu entry `glyph: icoGlyphs[...]` | `glyph: Ico.name` |

A stop control uses `Ico.stop`, a solid square; `Ico.square` stays an outline.
An icon the app draws on an accent fill passes `mono: true`, because that fill's
ink can be the text colour and would bring the apricot details with it.

An app that still draws Lucide icons of its own adds `lucide_icons_flutter` to
its pubspec; the kit no longer brings it. A test that loads icon fonts for its
pictures no longer needs to.
