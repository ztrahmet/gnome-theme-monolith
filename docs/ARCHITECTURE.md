# Architecture

Monolith keeps color definitions as flat Sass variables per variant, paired with small entry points for each desktop target and a shared GTK 4 layout stylesheet.

## Source Tree

```
src/
  colors/
    _light.scss       Flat palette variables for light mode
    _dark.scss        Flat palette variables for dark mode
  _emit.scss          GTK 4 token emission mixin
  gtk-4.0/
    light.scss        Light token entry point
    dark.scss         Dark token entry point
    style.scss        Shared unified glass chrome and content island styles
    solid.scss        Opaque chrome override (disables translucency and blur)
  gtk-3.0/            GTK 3 override base and entry points
  gnome-shell/        GNOME Shell base and entry points
  icons/              Monochrome folder icons and icon theme metadata
  index.theme.in      Theme metadata template
  README.dist.md      Archive manual-install guide
install.sh            End-user installer and monolith-theme CLI manager
tools/
  build.sh            Sass compilation and theme assembly
  check.sh            QA validation suite
  dev-setup.sh        Local development and pre-release installer
  fetch-upstream.sh   Fetches pinned upstream sources into vendor/
  package.sh          Creates release archives and SHA256SUMS in dist/
  preview.sh          Renders docs/previews/ from compiled CSS and icons
  schemes.sh          Generates GtkSourceView schemes and Ptyxis palette
```

## Build Pipeline

`tools/build.sh` compiles the `light` and `dark` variants and assembles two theme packages (`Monolith` and `Monolith-dark`):

- **GTK 4**: Compiles `light.scss`, `dark.scss`, `style.scss`, and `solid.scss` with `sassc`. For plain GTK 4 apps, `gtk.css` and `gtk-dark.css` import GTK's Default base followed by variant tokens and `gtk4-style.css`. For libadwaita apps, `libadwaita.css` (glass, default) and `libadwaita-solid.css` (opaque, no blur) emit the active variant's tokens, wrap the opposite variant in `@media (prefers-color-scheme: ...)`, and append the shared layout sheet once so rules stay deduplicated and react to live theme switching.
- **GTK 3**: Bundles upstream `adw-gtk3` and appends our named-color overrides from `src/gtk-3.0/_base.scss`.
- **GNOME Shell**: Compiles upstream Shell Sass with neutral base variables and substitutes runtime `-st-accent-*` keywords with literal monochrome hex values.
- **Icons**: Copies `src/icons/` into `build/icons/Monolith/` (preserving symlinks); one neutral set serves both variants and inherits Adwaita for non-overridden icons.
- **Editor Schemes and Terminal Palette**: Generates complete GtkSourceView 5 (`build/schemes/`) and GtkSourceView 4/3 (`build/schemes/gtksourceview-4/`) schemes from upstream Adwaita plus `build/schemes/ptyxis/Monolith.palette` for Ptyxis, leaving syntax and ANSI semantic colors native.

## Design Rules

1. **Libadwaita User Overlay**: Libadwaita ignores `~/.local/share/themes`; `install.sh` symlinks `~/.config/gtk-4.0/gtk.css` to the active theme's `libadwaita.css` (or `libadwaita-solid.css` when transparency is disabled via `monolith-theme --no-transparency`).
2. **Variant-Independent GTK 4 Layout**: `src/gtk-4.0/style.scss` resolves all colors through CSS custom properties (`--window-shell-bg-color`, `--island-border-color`, `--window-bg-color`, etc.) rather than duplicating rules per variant.
3. **Self-Contained GTK 3**: Bundling `adw-gtk3` avoids runtime `@import` failures across distros.
4. **Native Status Colors**: Error, warning, success, and destructive colors are never overridden.
5. **Non-Intrusive Schemes**: Installation only replaces untouched Adwaita/GNOME defaults; user-chosen editor schemes and terminal palettes are preserved.
