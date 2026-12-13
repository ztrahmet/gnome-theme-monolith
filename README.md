# Monolith

A monochrome GTK and GNOME Shell theme for GNOME 51 / GTK 4.24+.

Monolith strips Adwaita's blue tint to restore neutral Light and Dark grays, and pairs unified blurred glass window chrome with rounded opaque content islands on GTK 4.24+.

| | |
|---|---|
| **Monolith**<br>![Monolith](docs/previews/monolith.png) | **Monolith-dark**<br>![Monolith Dark](docs/previews/monolith-dark.png) |

## Installation

```bash
curl -fsSL https://raw.githubusercontent.com/ztrahmet/gnome-theme-monolith/main/install.sh | bash
```

This installs the themes, icons, editor schemes, and the `monolith-theme` CLI manager in `~/.local/bin`.

> **Note**: GNOME Shell theming requires the [User Themes](https://extensions.gnome.org/extension/19/user-themes/) extension.

## Theme Manager

Manage your installation with `monolith-theme`:

```bash
monolith-theme                      # Interactive menu
monolith-theme --install [Variant]  # Select variant (Monolith or Monolith-dark)
monolith-theme --status             # Show active theme and configuration
monolith-theme --transparency       # Enable blurred glass chrome (default)
monolith-theme --no-transparency    # Disable transparency and blur (opaque chrome)
monolith-theme --schemes            # Match GtkSourceView editors to the theme
monolith-theme --flatpak            # Enable Flatpak theming
monolith-theme --uninstall          # Revert and uninstall
```

## Design

- **Neutral Palette**: Removes Adwaita's blue cast across Light and Dark surfaces. Accents use neutral gray, and elements drawn on top of accents (labels, checkmarks, switch knobs) match the window background so accents stay monochrome. Status colors (error, warning, success) remain native.
- **Unified Glass Chrome and Content Islands**: On GTK 4.24+, application windows share one blurred `0.88`-opacity neutral glass material across the window (`15px` native outer corners), sidebars, and top/bottom headerbars. Main content sits inside as an opaque `10px`-rounded island inset `5px` on its non-bar edges, aligning concentrically with the `15px` window curve and native libadwaita `9px` controls and rows. Maximized and tiled windows drop outer rounding while keeping the island; fullscreen collapses framing edge-to-edge. Transparency is enabled by default and can be turned off with `monolith-theme --no-transparency` for opaque chrome without blur.
- **Icons**: Ships a `Monolith` icon theme that recolors Adwaita folder icons to monochrome and inherits Adwaita for everything else.
- **Editor Schemes and Terminal Palette**: Installs complete GtkSourceView 5/4/3 schemes (Text Editor, Builder, gedit, Meld) and a neutral `Monolith.palette` for Ptyxis (GNOME Terminal replacement), replacing untouched Adwaita/GNOME defaults without overriding custom choices. Syntax and ANSI semantic colors stay native. Use `monolith-theme --schemes` or `--no-schemes` to toggle.

### Lock Screen (Optional)

The lock screen runs with extensions disabled, so it keeps the default Shell theme. To include it, add `unlock-dialog` to the User Themes extension's session modes:

```jsonc
// /usr/share/gnome-shell/extensions/user-theme@gnome-shell-extensions.gcampax.github.com/metadata.json
"session-modes": ["user", "unlock-dialog"]
```

Log out to apply. Updating `gnome-shell-extensions` resets this change.

## Building and Local Development

```bash
make build       # Compile and assemble themes in build/themes/
make check       # Run QA validation checks
make dev         # Full local dev setup (build, check, install + monolith-theme)
make dev-release # Pre-release test (build, package dist/, verify checksum, install archive)
make install     # Full install from local source
make dist        # Create release archives in dist/
make clean       # Remove build and dist artifacts
make preview     # Regenerate docs/previews/ (requires ImageMagick)
```

For quick iteration from a local checkout without touching GitHub releases, run `tools/dev-setup.sh` directly (see `tools/dev-setup.sh --help` for flags like `--skip-check`, `--archive`, or selecting a variant).

**Requirements**: `sassc`, `make`, `curl`, `tar`, `zip`.

## Documentation

- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md): Source layout and build pipeline.
- [docs/PALETTE.md](docs/PALETTE.md): Color tokens and design rules.

## License and Credits

- GTK 3 base from [adw-gtk3](https://github.com/lassekongo83/adw-gtk3) (LGPL-2.1-only).
- Upstream assets from [libadwaita](https://gitlab.gnome.org/GNOME/libadwaita) and [gnome-shell](https://gitlab.gnome.org/GNOME/gnome-shell).
- Licensed under **GPL-3.0-or-later** (see [LICENSE](LICENSE)).
