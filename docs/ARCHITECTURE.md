# Architecture

Monolith stores each variant as flat Sass variables, paired with small per-target entry points and one shared GTK 4 layout stylesheet.

## Source Tree

```text
src/
  colors/
    _light.scss       Light palette variables
    _dark.scss        Dark palette variables
  _emit.scss          GTK 4 token emission mixin
  gtk-4.0/
    light.scss        Light token entry point
    dark.scss         Dark token entry point
    style.scss        Shared GTK 4 glass chrome, islands, and floating overlays
    solid.scss        Opaque override (disables transparency and blur)
  gtk-3.0/            GTK 3 override base and entry points
  gnome-shell/        GNOME Shell base and entry points
  icons/              Monochrome folder icons and metadata
  index.theme.in      Theme metadata template
  README.dist.md      Release archive install guide
install.sh            Installer and monolith-theme CLI
tools/
  build.sh            Sass build and theme assembly
  check.sh            QA validation suite
  dev-setup.sh        Local dev and pre-release test installer
  fetch-upstream.sh   Fetches pinned upstream sources into vendor/
  package.sh          Builds release archives and SHA256SUMS in dist/
  preview.sh          Renders docs/previews/ from compiled CSS and icons
  schemes.sh          Generates GtkSourceView schemes and Ptyxis palette
```

## Build Pipeline

`tools/build.sh` compiles the `light` and `dark` variants into `build/themes/Monolith` and `build/themes/Monolith-dark`:

- **GTK 4 (libadwaita)**: Builds `libadwaita.css` (glass, default) and `libadwaita-solid.css` (opaque, no blur). Each emits the active variant's tokens, wraps the opposite variant in `@media (prefers-color-scheme: ...)` for live switching, and appends the shared layout sheet once.
- **GTK 4 (plain GTK apps)**: Bundles compiled vendored `libadwaita/gtk.scss` and its symbolic SVGs (`gtk-4.0/assets/`) into `gtk.css` and `gtk-dark.css` instead of GTK's blue-hardcoded Default theme, then layers Monolith tokens and layout on top.
- **GTK 3**: Bundles upstream `adw-gtk3` and appends neutral named-color and contrast overrides from `src/gtk-3.0/_base.scss`.
- **GNOME Shell**: Compiles upstream Shell Sass with neutral base variables and replaces runtime `-st-accent-*` keywords with literal hex colors.
- **Icons**: Copies `src/icons/` into `build/icons/Monolith/` (preserving symlinks). One neutral set serves both variants and inherits Adwaita for non-overridden icons.
- **Schemes and Palette**: Generates GtkSourceView 5/4/3 schemes and `Monolith.palette` for Ptyxis from upstream Adwaita, keeping syntax and ANSI colors native.

## Design Rules

1. **Libadwaita User Overlay**: Libadwaita ignores `~/.local/share/themes`, so `install.sh` symlinks `~/.config/gtk-4.0/gtk.css` to `libadwaita.css` (or `libadwaita-solid.css` with `--no-transparency`).
2. **Variant-Independent GTK 4 Layout**: `src/gtk-4.0/style.scss` reads all colors through CSS custom properties so layout rules are written once and react to live light/dark switching.
3. **Self-Contained GTK 3**: Bundling `adw-gtk3` prevents broken runtime `@import` paths across distros.
4. **Native Status Colors**: Error, warning, success, and destructive colors are never emitted by `src/`.
5. **Non-Intrusive Schemes**: Installation only swaps untouched Adwaita/GNOME defaults and preserves user choices.
