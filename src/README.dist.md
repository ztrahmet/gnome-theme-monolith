# Monolith @VERSION@

A monochrome GTK and GNOME Shell theme with island panels and GTK 4.24 backdrop blur (GNOME 51+).

**Recommended**: run the installer to set up everything along with the `monolith-theme` manager:

```bash
curl -fsSL https://raw.githubusercontent.com/ztrahmet/gnome-theme-monolith/main/install.sh | bash
```

The steps below cover manual installation from this archive.

## Contents

```
themes/     Monolith, Monolith-dark
icons/      Monolith icon theme (folder icons; inherits Adwaita)
schemes/    GtkSourceView editor schemes and Ptyxis terminal palette
```

## Manual Installation

Copy each directory into your home directory:

```bash
mkdir -p ~/.local/share/themes ~/.local/share/icons \
         ~/.local/share/gtksourceview-5/styles \
         ~/.local/share/org.gnome.Ptyxis/palettes

cp -r  themes/*                      ~/.local/share/themes/
cp -a  icons/Monolith                ~/.local/share/icons/
cp     schemes/*.xml                 ~/.local/share/gtksourceview-5/styles/
cp     schemes/ptyxis/Monolith.palette ~/.local/share/org.gnome.Ptyxis/palettes/
```

> Use `cp -a` for icons so `icons/Monolith/scalable/status/folder-open.svg` stays a symlink.

Select a variant (`Monolith` or `Monolith-dark`):

```bash
gsettings set org.gnome.desktop.interface gtk-theme    'Monolith-dark'
gsettings set org.gnome.desktop.interface icon-theme   'Monolith'
gsettings set org.gnome.shell.extensions.user-theme name 'Monolith-dark'
```

Libadwaita apps ignore theme directories, so link the GTK 4 overlay (use `libadwaita-solid.css` for opaque chrome without blur):

```bash
mkdir -p ~/.config/gtk-4.0
ln -sfn ~/.local/share/themes/Monolith-dark/gtk-4.0/libadwaita.css ~/.config/gtk-4.0/gtk.css
```

Restart running GTK apps to apply.

## Optional

**Editor schemes**: in Text Editor or Builder, pick `Monolith` or `Monolith Dark` under Appearance.

**Flatpak apps**: grant read-only access to your local themes and GTK config:

```bash
flatpak override --user --filesystem=xdg-data/themes:ro \
                        --filesystem=xdg-config/gtk-4.0:ro \
                        --filesystem=xdg-config/gtk-3.0:ro
```

## Uninstalling

```bash
rm -rf ~/.local/share/themes/Monolith ~/.local/share/themes/Monolith-dark ~/.local/share/icons/Monolith
rm -f  ~/.local/share/gtksourceview-5/styles/Monolith*.xml ~/.local/share/org.gnome.Ptyxis/palettes/Monolith.palette ~/.config/gtk-4.0/gtk.css
gsettings reset org.gnome.desktop.interface gtk-theme
gsettings reset org.gnome.desktop.interface icon-theme
gsettings reset org.gnome.shell.extensions.user-theme name
```

## Notes

- GNOME Shell theming requires the [User Themes](https://extensions.gnome.org/extension/19/user-themes/) extension.
- GTK 3 support is based on [adw-gtk3](https://github.com/lassekongo83/adw-gtk3) (LGPL-2.1-only); see `LICENSE.adw-gtk3` inside each theme.
- Licensed under **GPL-3.0-or-later** (see `LICENSE`).
