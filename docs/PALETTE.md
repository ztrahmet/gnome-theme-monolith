# Palette Reference

Palettes live as flat, hand-editable Sass variables in `src/colors/_light.scss` and `src/colors/_dark.scss`. Both strip Adwaita's blue cast into pure neutral grays.

## Token Groups

Both files define the same variable set:

- **GTK named colors**: Window, view, headerbar, sidebar, secondary sidebar, card, dialog, popover, thumbnail, shade, scrollbar outline, and accent surfaces.
- **Custom properties**: Active toggle colors, overview surface, and border opacity.
- **Neutral ramp**: De-tinted grays (`$light-1`..`$light-5`, `$dark-1`..`$dark-5`).
- **Chrome overrides**: Base tones for toasts, tooltips, and window outlines.
- **Window shell glass**: Translucent chrome tints (`$window-shell-bg-color`, `$window-shell-backdrop-color`) and `$island-border-color` for overlay drawers and High Contrast outlines.
- **Floating overlay glass**: Per-surface tints tuned for legibility over app content (`$popover-glass-bg-color`, `$osd-popover-glass-bg-color`, `$tooltip-glass-bg-color`, `$toast-glass-bg-color`, `$floating-glass-bg-color`, `$floating-glass-backdrop-color`, `$osd-box-glass-bg-color`). `solid.scss` maps all glass tokens back to opaque surfaces and disables blur.
- **GTK 3**: Border and insensitive state colors (surfaces reuse the shared GTK named colors).
- **GNOME Shell**: Panel, card, overview, and OSD (`#2e2e2e` in both variants) surfaces.

## Invariants

- **Monochrome Accent**: `$accent-fg-color` always equals `$window-bg-color`, enforced by `tools/check.sh`.
- **Opaque `--window-bg-color`**: Translucency lives on dedicated `--*-glass-*` and `--window-shell-*` tokens so content islands, dialogs, sheets, and accent foregrounds stay opaque.
- **Native Status Colors**: Error, warning, success, and destructive colors are never overridden.
- **Flat Variables**: Colors are edited directly without Sass maps or color-generation helpers.
