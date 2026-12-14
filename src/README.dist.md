# Monolith @VERSION@

A monochrome GTK and GNOME Shell theme with frosted glass chrome and floating controls on GTK 4.24+ (GNOME 51+).

**Recommended**: run the installer to set up everything along with the `monolith-theme` manager:

```bash
curl -fsSL https://raw.githubusercontent.com/ztrahmet/gnome-theme-monolith/main/install.sh | bash
```

Use the steps below for manual installation from this archive.

## Contents

```text
themes/     Monolith, Monolith-dark
icons/      Monolith icon theme (monochrome folders, inherits Adwaita)
schemes/    GtkSourceView 5/4/3 schemes and Ptyxis terminal palette
```

## Manual Installation

Copy each directory into your home directory:

```bash
mkdir -p ~/.local/share/themes ~/.local/share/icons \
         ~/.local/share/gtksourceview-5/styles \
         ~/.local/share/gtksourceview-4/styles \
         ~/.local/share/gtksourceview-3.0/styles \
         ~/.local/share/org.gnome.Ptyxis/palettes

cp -r  themes/*                        ~/.local/share/themes/
cp -a  icons/Monolith                  ~/.local/share/icons/
cp     schemes/*.xml                   ~/.local/share/gtksourceview-5/styles/
cp     schemes/gtksourceview-4/*.xml   ~/.local/share/gtksourceview-4/styles/
cp     schemes/gtksourceview-4/*.xml   ~/.local/share/gtksourceview-3.0/styles/
cp     schemes/ptyxis/Monolith.palette ~/.local/share/org.gnome.Ptyxis/palettes/
```

> [!NOTE]
> Use `cp -a` for icons so `folder-open.svg` stays a symlink.

Apply a variant (`Monolith` or `Monolith-dark`):

```bash
gsettings set org.gnome.desktop.interface gtk-theme    'Monolith-dark'
gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark'
gsettings set org.gnome.desktop.interface icon-theme   'Monolith'
gsettings set org.gnome.shell.extensions.user-theme name 'Monolith-dark'
```

For `Monolith` (light), set `color-scheme` to `'default'`.

Link the GTK 4 overlay for libadwaita apps (use `libadwaita-solid.css` to disable transparency and blur):

```bash
mkdir -p ~/.config/gtk-4.0
ln -sfn ~/.local/share/themes/Monolith-dark/gtk-4.0/libadwaita.css ~/.config/gtk-4.0/gtk.css
```

Restart running GTK apps to apply.

## Optional

**Editor schemes**: in Text Editor or Builder, select `Monolith` or `Monolith Dark` under Appearance.

**Flatpak apps**: allow read-only access to your local theme and GTK directories:

```bash
flatpak override --user --filesystem=xdg-data/themes:ro \
                        --filesystem=xdg-data/icons:ro \
                        --filesystem=xdg-data/gtksourceview-5:ro \
                        --filesystem=xdg-data/gtksourceview-4:ro \
                        --filesystem=xdg-data/gtksourceview-3.0:ro \
                        --filesystem=xdg-data/org.gnome.Ptyxis:ro \
                        --filesystem=xdg-config/gtk-4.0:ro \
                        --filesystem=xdg-config/gtk-3.0:ro
```

## Uninstalling

```bash
rm -rf ~/.local/share/themes/Monolith ~/.local/share/themes/Monolith-dark ~/.local/share/icons/Monolith
rm -f  ~/.local/share/gtksourceview-5/styles/Monolith*.xml \
       ~/.local/share/gtksourceview-4/styles/Monolith*.xml \
       ~/.local/share/gtksourceview-3.0/styles/Monolith*.xml \
       ~/.local/share/org.gnome.Ptyxis/palettes/Monolith.palette \
       ~/.config/gtk-4.0/gtk.css
gsettings reset org.gnome.desktop.interface gtk-theme
gsettings reset org.gnome.desktop.interface icon-theme
gsettings reset org.gnome.shell.extensions.user-theme name
```

## Notes

- GNOME Shell theming requires the [User Themes](https://extensions.gnome.org/extension/19/user-themes/) extension.
- GTK 3 base from [adw-gtk3](https://github.com/lassekongo83/adw-gtk3) (LGPL-2.1-only); see `LICENSE.adw-gtk3` inside each theme.
- Licensed under **GPL-3.0-or-later** (see [LICENSE](LICENSE)).
