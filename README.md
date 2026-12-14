# Monolith

A monochrome GTK and GNOME Shell theme for GNOME 51 / GTK 4.24+.

Monolith strips Adwaita's blue tint into pure neutral grays and pairs frosted glass chrome and floating controls with crisp, opaque content surfaces on GTK 4.24+.

| | |
|---|---|
| **Monolith**<br>![Monolith](docs/previews/monolith.png) | **Monolith-dark**<br>![Monolith Dark](docs/previews/monolith-dark.png) |

## Installation

```bash
curl -fsSL https://raw.githubusercontent.com/ztrahmet/gnome-theme-monolith/main/install.sh | bash
```

Installs the Light and Dark themes, monochrome folder icons, editor and terminal schemes, and the `monolith-theme` CLI in `~/.local/bin`.

> [!NOTE]
> GNOME Shell theming requires the [User Themes](https://extensions.gnome.org/extension/19/user-themes/) extension.

## Theme Manager

```bash
monolith-theme                      # Interactive menu
monolith-theme --install [Variant]  # Install or switch (Monolith / Monolith-dark)
monolith-theme --status             # Show active theme and settings
monolith-theme --transparency       # Enable frosted glass (default)
monolith-theme --no-transparency    # Switch to solid opaque chrome without blur
monolith-theme --schemes            # Match GtkSourceView editors and Ptyxis
monolith-theme --flatpak            # Enable Flatpak theming
monolith-theme --uninstall          # Revert and remove everything
```

## Design

- **Pure Neutral Palette**: Removes Adwaita's blue cast across Light and Dark modes. Accents stay monochrome, with foreground elements matching the window surface. Status colors (error, warning, success) stay native.
- **Frosted Glass and Content Islands**: On GTK 4.24+, the window shell, sidebars, and top/bottom bars share one frosted glass backdrop. Main content sits inside as an opaque rounded island whose corners follow the window curve, framing barless edges with glass while sitting tight against sidebars and bars. Maximized and tiled windows flatten outer corners; fullscreen goes edge-to-edge.
- **Frosted Floating Controls**: Popovers, dropdowns, menus, toasts, corner info pills, tooltips, and floating zoom/OSD controls each carry their own tuned frost and blur so they stay legible over app content. Turn all transparency and blur off anytime with `monolith-theme --no-transparency`.
- **Icons**: Includes a `Monolith` icon theme with monochrome folder icons, inheriting Adwaita for everything else.
- **Editor and Terminal Schemes**: Ships GtkSourceView 5/4/3 schemes and a Ptyxis palette that match the theme while keeping syntax and ANSI colors native. Only replaces untouched Adwaita/GNOME defaults.

### Lock Screen (Optional)

The lock screen runs with extensions disabled. To apply Monolith there too, add `unlock-dialog` to User Themes' `session-modes`:

```jsonc
// /usr/share/gnome-shell/extensions/user-theme@gnome-shell-extensions.gcampax.github.com/metadata.json
"session-modes": ["user", "unlock-dialog"]
```

Log out to apply. Package updates to `gnome-shell-extensions` reset this edit.

## Development

```bash
make build       # Compile and assemble themes in build/themes/
make check       # Run QA checks
make dev         # Build, check, and install locally
make dev-release # Build, package dist/, verify checksum, install archive
make install     # Install from local source
make dist        # Build release archives in dist/
make preview     # Regenerate docs/previews/ (requires ImageMagick)
make clean       # Remove build/ and dist/
```

For faster local iteration, run `tools/dev-setup.sh --help`.

**Build dependencies**: `sassc`, `make`, `curl`, `tar`, `zip`.

## Docs

- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md): Source layout and build pipeline.
- [docs/PALETTE.md](docs/PALETTE.md): Color tokens and invariants.

## License and Credits

- GTK 3 base from [adw-gtk3](https://github.com/lassekongo83/adw-gtk3) (LGPL-2.1-only).
- Upstream assets from [libadwaita](https://gitlab.gnome.org/GNOME/libadwaita) and [gnome-shell](https://gitlab.gnome.org/GNOME/gnome-shell).
- Licensed under **GPL-3.0-or-later** (see [LICENSE](LICENSE)).
