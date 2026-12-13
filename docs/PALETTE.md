# Palette Reference

Color palettes live as flat, hand-editable Sass variables in `src/colors/_light.scss` and `src/colors/_dark.scss`.

## Variants

Monolith removes the blue cast from GNOME Adwaita's neutral surfaces to produce pure gray palettes in Light (`_light.scss`) and Dark (`_dark.scss`) modes.

## Token Groups

Both palette files define the same flat variables:

- **GTK named colors**: Window, view, headerbar, sidebar, secondary sidebar, card, dialog, popover, thumbnail, shade, and accent surfaces.
- **Custom properties**: Active toggle colors, overview background, and border opacity.
- **Neutral ramp**: De-tinted neutral steps (`$light-1` through `$light-5`, `$dark-1` through `$dark-5`).
- **Chrome overrides**: Hardcoded libadwaita elements (toasts, tooltips, window outline).
- **Unified glass shell and chrome**: Translucent window shell tints (`$window-shell-bg-color`, `$window-shell-backdrop-color`, lifted slightly over the opaque sidebar shade to balance `0.88` / `0.92` blur) and subtle edge border (`$island-border-color`) used by `src/gtk-4.0/style.scss`. With transparency disabled (`solid.scss`), the shell falls back directly to the opaque `$sidebar-bg-color` / `$sidebar-backdrop-color` tones.
- **GTK 3**: Headerbar background, border, and insensitive state colors.
- **GNOME Shell**: Base surfaces for the Shell panel, cards, OSD, and overview.

## Invariants

- **Monochrome Accent**: `$accent-fg-color` always equals `$window-bg-color`, so content drawn on an accented surface matches the window background. Checked by `tools/check.sh`.
- **Opaque `--window-bg-color`**: Window translucency uses dedicated `--window-shell-*` tokens instead of modifying `--window-bg-color`, keeping dialogs, sheets, banners, and accent foregrounds opaque.
- **Native Status Colors**: Error, warning, success, and destructive colors stay native and are never emitted by `src/`.
- **Flat Variables**: Colors are edited directly without nested Sass maps or color-generation helpers.
