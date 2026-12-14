#!/usr/bin/env bash
# Capture live theme previews in headless GNOME Shell 51 + GTK 4.24 using local build/
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
themes="$root/build/themes"
icons="$root/build/icons"
out="$root/docs/previews"

for cmd in gnome-shell dbus-run-session python3 magick; do
  command -v "$cmd" >/dev/null || { echo "error: $cmd not found" >&2; exit 1; }
done
[ -d "$themes/Monolith" ] && [ -d "$themes/Monolith-dark" ] \
  || { echo "error: build/themes missing, run tools/build.sh" >&2; exit 1; }
mkdir -p "$out"

WIDTH=1060
HEIGHT=552

# Prepare wallpaper PNG (uses MONOLITH_PREVIEW_WALLPAPER, tools/preview-wallpaper.png, or SVG fallback)
make_wallpaper() {
  local dest="$1"
  local src="${MONOLITH_PREVIEW_WALLPAPER:-$root/tools/preview-wallpaper.png}"
  if [ -f "$src" ]; then
    magick "$src" -resize "${WIDTH}x${HEIGHT}^" -gravity center -extent "${WIDTH}x${HEIGHT}" -strip "$dest"
    return
  fi
  local svg="${dest%.png}.svg"
  cat > "$svg" <<EOF
<svg xmlns="http://www.w3.org/2000/svg" width="$WIDTH" height="$HEIGHT" viewBox="0 0 $WIDTH $HEIGHT">
  <rect width="$WIDTH" height="$HEIGHT" fill="#eae2d6"/>
  <path d="M-20,-20 L290,-20 L210,310 L-20,250 Z" fill="#c83724"/>
  <path d="M180,-20 L480,-20 L380,320 L120,240 Z" fill="#18498c"/>
  <path d="M420,-20 L740,-20 L650,270 L360,290 Z" fill="#8b4d2e"/>
  <path d="M-20,230 L260,280 L220,580 L-20,580 Z" fill="#3a2318"/>
  <path d="M620,160 L1080,80 L1080,420 L680,460 Z" fill="#121316"/>
  <path d="M580,340 L1080,260 L1080,580 L520,580 Z" fill="#c83724"/>
  <path d="M680,410 L1080,340 L1080,580 L640,580 Z" fill="#6f3a20"/>
</svg>
EOF
  magick "$svg" -strip "$dest"
  rm -f "$svg"
}

capture_variant() {
  local variant="$1" theme="$2" out_name="$3"
  local rundir scheme raw_png wp_png ext_dir app_py
  rundir="$(mktemp -d /tmp/monolith-preview-XXXXXX)"
  chmod 700 "$rundir"
  trap 'rm -rf "$rundir"' RETURN

  [ "$variant" = "light" ] && scheme="default" || scheme="prefer-dark"
  raw_png="$rundir/raw.png"
  wp_png="$rundir/wallpaper.png"
  make_wallpaper "$wp_png"

  mkdir -p "$rundir/config/glib-2.0/settings" \
           "$rundir/config/gtk-4.0" \
           "$rundir/data/gnome-shell/extensions/monolith-preview@local" \
           "$rundir/data/icons/hicolor/scalable/actions" \
           "$rundir/data/themes" \
           "$rundir/cache"

  ln -sfn "$themes/$theme/gtk-4.0/libadwaita.css" "$rundir/config/gtk-4.0/gtk.css"
  ln -sfn "$icons/Monolith" "$rundir/data/icons/Monolith"
  ln -sfn "$themes/$theme" "$rundir/data/themes/$theme"
  if command -v gresource >/dev/null && [ -x /usr/bin/nautilus ]; then
    gresource extract /usr/bin/nautilus \
      /org/gnome/nautilus/icons/scalable/actions/network-computer-symbolic.svg \
      > "$rundir/data/icons/hicolor/scalable/actions/network-computer-symbolic.svg" 2>/dev/null || true
  fi

  cat > "$rundir/config/glib-2.0/settings/keyfile" <<EOF
[org/gnome/shell]
disable-extension-version-validation=true
enabled-extensions=['monolith-preview@local']
welcome-dialog-last-shown-version='99.0'

[org/gnome/desktop/notifications]
show-banners=false

[org/gnome/desktop/interface]
color-scheme='$scheme'
gtk-theme='$theme'
icon-theme='Monolith'
show-battery-percentage=true
enable-animations=false

[org/gnome/desktop/wm/preferences]
button-layout=':minimize,maximize,close'
EOF

  # Sample GTK 4.24 + libadwaita 1.10 Files window styled by local build/
  app_py="$rundir/sample_files.py"
  cat > "$app_py" <<'PYEOF'
import sys, gi
gi.require_version("Gtk", "4.0")
gi.require_version("Gdk", "4.0")
gi.require_version("Adw", "1")
from gi.repository import Gtk, Gdk, Adw, GLib

variant = sys.argv[1]
Adw.init()
sm = Adw.StyleManager.get_default()
sm.set_color_scheme(
    Adw.ColorScheme.FORCE_LIGHT if variant == "light" else Adw.ColorScheme.FORCE_DARK
)

settings = Gtk.Settings.get_default()
settings.set_property("gtk-icon-theme-name", "Monolith")
settings.set_property("gtk-decoration-layout", ":minimize,maximize,close")

# Minimal app-local layout CSS matching Nautilus's own pathbar, grid tiles, and floating bar
prov = Gtk.CssProvider()
prov.load_from_string("""
  .nautilus-pathbar {
    background-color: color-mix(in srgb, currentColor 7%, transparent);
    border-radius: 8px;
    padding: 0;
    min-height: 32px;
  }
  .nautilus-sidebar-sep {
    margin: 4px 10px;
  }
  .nautilus-pathbar > button,
  .nautilus-pathbar > menubutton > button {
    min-height: 32px;
    padding-top: 0;
    padding-bottom: 0;
    border-radius: 8px;
  }
  .nautilus-pathbar > menubutton > button {
    border-top-left-radius: 0;
    border-bottom-left-radius: 0;
    background-color: color-mix(in srgb, currentColor 11%, transparent);
  }
  .nautilus-grid flowboxchild {
    border-radius: 10px;
    padding: 8px 6px;
    margin: 4px;
  }
  .nautilus-grid flowboxchild:selected {
    background-color: color-mix(in srgb, currentColor 12%, transparent);
    color: inherit;
  }
  .floating-bar {
    padding: 5px 12px;
    margin: 4px;
    font-size: 0.9em;
  }
  .sample-popover-row {
    padding: 5px 8px;
    border-radius: 7px;
  }
  .sample-popover-row.hovered {
    background-color: color-mix(in srgb, currentColor 9%, transparent);
  }
  .sample-popover-row.dimmed {
    opacity: 0.42;
  }
  .sample-shortcut {
    opacity: 0.50;
    font-size: 0.9em;
  }
""")
Gtk.StyleContext.add_provider_for_display(
    Gdk.Display.get_default(), prov, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
)

loop = GLib.MainLoop()
win = Adw.Window(default_width=708, default_height=488)
win.set_title("Documents")

split = Adw.NavigationSplitView()
split.set_min_sidebar_width(176)
split.set_max_sidebar_width(176)

# --- Sidebar ---
sb_tv = Adw.ToolbarView()
sb_hb = Adw.HeaderBar()
sb_hb.set_show_end_title_buttons(False)
sb_hb.set_show_start_title_buttons(False)
btn_search = Gtk.Button.new_from_icon_name("system-search-symbolic")
btn_menu = Gtk.Button.new_from_icon_name("open-menu-symbolic")
sb_hb.pack_start(btn_search)
sb_hb.set_title_widget(Adw.WindowTitle.new("Files", ""))
sb_hb.pack_end(btn_menu)
sb_tv.add_top_bar(sb_hb)

lb = Gtk.ListBox()
lb.add_css_class("navigation-sidebar")
lb.set_selection_mode(Gtk.SelectionMode.SINGLE)

icon_theme = Gtk.IconTheme.get_for_display(Gdk.Display.get_default())
net_icon = "network-computer-symbolic" if icon_theme.has_icon("network-computer-symbolic") else "network-server-symbolic"

places = [
    ("user-home-symbolic", "Home", False),
    ("document-open-recent-symbolic", "Recent", False),
    ("starred-symbolic", "Starred", False),
    (net_icon, "Network", False),
    ("user-trash-symbolic", "Trash", False),
    ("folder-download-symbolic", "Downloads", True),
    ("folder-documents-symbolic", "Documents", False),
    ("folder-pictures-symbolic", "Pictures", False),
    ("folder-videos-symbolic", "Videos", False),
    ("folder-music-symbolic", "Music", False),
    ("drive-harddisk-solidstate-symbolic", "256 GB Volume", True),
]

sep_rows = set()
sel_sb_row = None
for icon_name, label_text, sep_before in places:
    row = Gtk.ListBoxRow()
    hbox = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=10)
    hbox.set_margin_start(6)
    hbox.set_margin_end(6)
    img = Gtk.Image.new_from_icon_name(icon_name)
    img.set_pixel_size(16)
    lbl = Gtk.Label(label=label_text, xalign=0)
    hbox.append(img)
    hbox.append(lbl)
    row.set_child(hbox)
    lb.append(row)
    if sep_before:
        sep_rows.add(row)
    if label_text == "Documents":
        sel_sb_row = row

def header_fn(row, _before):
    if row in sep_rows:
        s = Gtk.Separator(orientation=Gtk.Orientation.HORIZONTAL)
        s.add_css_class("nautilus-sidebar-sep")
        row.set_header(s)

lb.set_header_func(header_fn)
lb.select_row(sel_sb_row)
sb_sc = Gtk.ScrolledWindow(hscrollbar_policy=Gtk.PolicyType.NEVER, vscrollbar_policy=Gtk.PolicyType.EXTERNAL)
sb_sc.set_child(lb)
sb_tv.set_content(sb_sc)

# --- Content pane ---
ct_tv = Adw.ToolbarView()
ct_hb = Adw.HeaderBar()
ct_hb.set_show_start_title_buttons(False)
ct_hb.set_show_end_title_buttons(True)

btn_back = Gtk.Button.new_from_icon_name("go-previous-symbolic")
btn_fwd = Gtk.Button.new_from_icon_name("go-next-symbolic")
btn_fwd.set_sensitive(False)
ct_hb.pack_start(btn_back)
ct_hb.pack_start(btn_fwd)

# Nautilus-style path bar with trailing MenuButton opening a real frosted Popover
pathbar = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=0)
pathbar.add_css_class("nautilus-pathbar")
pathbar.set_size_request(282, -1)
pathbar.set_hexpand(True)

pb_btn = Gtk.Button()
pb_btn.add_css_class("flat")
pb_btn.set_hexpand(True)
pb_inner = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
pb_inner.set_margin_start(4)
pb_icon = Gtk.Image.new_from_icon_name("folder-documents-symbolic")
pb_icon.set_pixel_size(16)
pb_lbl = Gtk.Label(label="Documents")
pb_inner.append(pb_icon)
pb_inner.append(pb_lbl)
pb_btn.set_child(pb_inner)

mb_ctx = Gtk.MenuButton()
mb_ctx.set_icon_name("view-more-symbolic")
mb_ctx.add_css_class("flat")

# Real GtkPopover styled with Monolith's frosted popover glass & blur
pop = Gtk.Popover()
pop.set_has_arrow(True)
pop.set_autohide(False)
pbox = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2)
pbox.set_size_request(162, -1)

menu_items = [
    ("New Folder...", "Shift+Ctrl+N", False, True, False),
    ("New Document", None, True, False, True),
    ("Open With...", None, False, False, False),
    ("Open in Console", None, False, False, False),
    None,
    ("Reload", "F5", False, False, False),
    ("Add to Bookmarks", None, False, False, False),
    ("Copy Location", None, False, False, False),
    None,
    ("Paste", None, False, True, False),
    ("Select All", None, False, False, False),
    None,
    ("Properties", "Alt+Return", False, False, False),
]
for item in menu_items:
    if item is None:
        s = Gtk.Separator(orientation=Gtk.Orientation.HORIZONTAL)
        s.set_margin_top(3)
        s.set_margin_bottom(3)
        pbox.append(s)
        continue
    txt, accel, hovered, dimmed, has_sub = item
    rbox = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
    rbox.add_css_class("sample-popover-row")
    if hovered:
        rbox.add_css_class("hovered")
    if dimmed:
        rbox.add_css_class("dimmed")
    l = Gtk.Label(label=txt, xalign=0)
    l.set_hexpand(True)
    rbox.append(l)
    if accel:
        al = Gtk.Label(label=accel, xalign=1)
        al.add_css_class("sample-shortcut")
        rbox.append(al)
    elif has_sub:
        ar = Gtk.Image.new_from_icon_name("go-next-symbolic")
        ar.set_pixel_size(14)
        ar.set_opacity(0.7)
        rbox.append(ar)
    pbox.append(rbox)

pop.set_child(pbox)
mb_ctx.set_popover(pop)

pathbar.append(pb_btn)
pathbar.append(mb_ctx)
ct_hb.set_title_widget(pathbar)

btn_view = Gtk.Button.new_from_icon_name("view-list-symbolic")
btn_opts = Gtk.Button.new_from_icon_name("pan-down-symbolic")
ct_hb.pack_end(btn_opts)
ct_hb.pack_end(btn_view)
ct_tv.add_top_bar(ct_hb)

# Content island: real monochrome folder icons + frosted .floating-bar overlay
overlay = Gtk.Overlay()
sc = Gtk.ScrolledWindow(hscrollbar_policy=Gtk.PolicyType.NEVER, vscrollbar_policy=Gtk.PolicyType.NEVER)
sc.add_css_class("view")

flow = Gtk.FlowBox()
flow.add_css_class("nautilus-grid")
flow.set_max_children_per_line(3)
flow.set_min_children_per_line(3)
flow.set_homogeneous(True)
flow.set_selection_mode(Gtk.SelectionMode.SINGLE)
flow.set_valign(Gtk.Align.START)
flow.set_margin_top(14)
flow.set_margin_bottom(14)
flow.set_margin_start(8)
flow.set_margin_end(166)
flow.set_column_spacing(6)
flow.set_row_spacing(12)

folders = [
    ("folder", "Archive"),
    ("folder-documents", "Projects"),
    ("folder-music", "Audio"),
    ("folder", "Design"),
    ("folder", "Notes"),
    ("folder-templates", "Templates"),
    ("folder", "Assets"),
    ("folder", "Drafts"),
    ("folder", "Scripts"),
]

sel_tile = None
for icon_name, label_text in folders:
    vbox = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
    vbox.set_halign(Gtk.Align.CENTER)
    img = Gtk.Image.new_from_icon_name(icon_name)
    img.set_pixel_size(56)
    lbl = Gtk.Label(label=label_text)
    vbox.append(img)
    vbox.append(lbl)
    child = Gtk.FlowBoxChild()
    child.set_child(vbox)
    flow.append(child)
    if label_text == "Projects":
        sel_tile = child

flow.select_child(sel_tile)
sc.set_child(flow)
overlay.set_child(sc)

fbar = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL)
fbar.add_css_class("floating-bar")
fbar.set_halign(Gtk.Align.END)
fbar.set_valign(Gtk.Align.END)
fbar.append(Gtk.Label(label='"Projects" selected (containing 14 items)'))
overlay.add_overlay(fbar)

ct_tv.set_content(overlay)

split.set_sidebar(Adw.NavigationPage.new(sb_tv, "Files"))
split.set_content(Adw.NavigationPage.new(ct_tv, "Documents"))
win.set_content(split)
win.present()

GLib.timeout_add(450, lambda: (mb_ctx.popup(), False)[1])
GLib.timeout_add(12000, lambda: (loop.quit(), False)[1])
loop.run()
PYEOF

  # Isolated GNOME Shell 51 preview extension
  ext_dir="$rundir/data/gnome-shell/extensions/monolith-preview@local"
  cat > "$ext_dir/metadata.json" <<'META'
{
  "uuid": "monolith-preview@local",
  "name": "Monolith Preview Capture",
  "description": "Headless preview capture harness",
  "shell-version": ["51"]
}
META

  cat > "$ext_dir/extension.js" <<EXTJS
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import Clutter from 'gi://Clutter';
import Shell from 'gi://Shell';
import St from 'gi://St';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import * as QuickSettings from 'resource:///org/gnome/shell/ui/quickSettings.js';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

const VARIANT = '$variant';
const THEME = '$theme';
const THEME_CSS = '$themes/$theme/gnome-shell/gnome-shell.css';
const WP_PNG = '$wp_png';
const APP_PY = '$app_py';
const RAW_PNG = '$raw_png';
const RUNDIR = '$rundir';
const WIDTH = $WIDTH;
const HEIGHT = $HEIGHT;

function sleep(ms) {
    return new Promise(resolve => GLib.timeout_add(GLib.PRIORITY_DEFAULT, ms, () => {
        resolve();
        return GLib.SOURCE_REMOVE;
    }));
}

async function grab(path) {
    const file = Gio.File.new_for_path(path);
    const stream = file.replace(null, false, Gio.FileCreateFlags.REPLACE_DESTINATION, null);
    const shooter = new Shell.Screenshot();
    await new Promise((resolve, reject) => {
        shooter.screenshot(false, stream, (src, res) => {
            try {
                src.screenshot_finish(res);
                stream.close(null);
                resolve();
            } catch (e) {
                reject(e);
            }
        });
    });
}

export default class MonolithPreviewExtension extends Extension {
    enable() {
        this._run().catch(e => {
            logError(e, 'MONOLITH_PREVIEW_ERROR');
            global.context.terminate();
        });
    }

    async _run() {
        await sleep(1100);

        // Apply wallpaper so GTK 4.24 GPU backdrop-filter blurs it
        const bg = new St.Widget({
            x: 0, y: 0, width: WIDTH, height: HEIGHT,
            style: \`background-image: url("file://\${WP_PNG}"); background-size: cover;\`,
        });
        Main.layoutManager._backgroundGroup.add_child(bg);

        // Apply local compiled Monolith GNOME Shell theme
        Main.setThemeStylesheet(THEME_CSS);
        Main.loadTheme();
        if (Main.overview.visible)
            Main.overview.hide();
        await sleep(300);

        // Populate Quick Settings with realistic anonymized GNOME 51 controls
        const qs = Main.panel.statusArea.quickSettings;
        const menu = qs.menu;
        const sysItem = qs._system?._systemItem;

        // Show battery pill (84%) & lock button on real SystemItem
        if (sysItem) {
            if (sysItem._powerToggle) {
                sysItem._powerToggle.title = '84%';
                sysItem._powerToggle.iconName = 'battery-level-80-symbolic';
                sysItem._powerToggle.visible = true;
            }
            for (const c of sysItem.child.get_children()) {
                if (c !== sysItem._desktopSpacer)
                    c.visible = true;
            }
            if (sysItem._desktopSpacer)
                sysItem._desktopSpacer.visible = false;
        }

        // Top bar indicators: Wi-Fi + Volume + Battery 84%
        const indBox = new St.BoxLayout({style_class: 'panel-status-indicators-box'});
        indBox.add_child(new St.Icon({icon_name: 'network-wireless-signal-excellent-symbolic', style_class: 'system-status-icon'}));
        indBox.add_child(new St.Icon({icon_name: 'audio-volume-medium-symbolic', style_class: 'system-status-icon'}));
        indBox.add_child(new St.Icon({icon_name: 'battery-level-80-symbolic', style_class: 'system-status-icon'}));
        indBox.add_child(new St.Label({text: '84%', y_align: Clutter.ActorAlign.CENTER}));
        qs._indicators.remove_all_children();
        qs._indicators.add_child(indBox);

        // Replace default headless subset with full 4-row sample Quick Settings grid
        const existing = menu._grid.get_children();
        for (const child of existing) {
            if (child !== sysItem)
                menu._grid.remove_child(child);
        }

        const volSlider = new QuickSettings.QuickSlider({
            iconName: 'audio-volume-medium-symbolic',
            menuEnabled: true,
        });
        volSlider.slider.value = 0.62;
        menu.addItem(volSlider, 2);

        const wifi = new QuickSettings.QuickMenuToggle({
            title: 'Wi-Fi',
            subtitle: 'Monolith_5G',
            iconName: 'network-wireless-signal-excellent-symbolic',
            checked: true,
        });
        const bt = new QuickSettings.QuickMenuToggle({
            title: 'Bluetooth',
            iconName: 'bluetooth-active-symbolic',
            checked: true,
        });
        const power = new QuickSettings.QuickMenuToggle({
            title: 'Power Mode',
            subtitle: 'Balanced',
            iconName: 'power-profile-balanced-symbolic',
            checked: false,
        });
        const night = new QuickSettings.QuickToggle({
            title: 'Night Light',
            iconName: 'night-light-symbolic',
            checked: false,
        });
        const darkStyle = new QuickSettings.QuickToggle({
            title: 'Dark Style',
            iconName: 'dark-mode-symbolic',
            checked: VARIANT === 'dark',
        });
        const dnd = new QuickSettings.QuickToggle({
            title: 'Do Not Disturb',
            iconName: 'notifications-disabled-symbolic',
            checked: false,
        });
        const airplane = new QuickSettings.QuickToggle({
            title: 'Airplane Mode',
            iconName: 'airplane-mode-symbolic',
            checked: false,
        });
        const batt = new QuickSettings.QuickMenuToggle({
            title: 'Battery',
            subtitle: 'Conservation',
            iconName: 'battery-level-80-symbolic',
            checked: false,
        });

        for (const item of [wifi, bt, power, night, darkStyle, dnd, airplane, batt])
            menu.addItem(item, 1);

        // Launch the real GTK 4.24 + libadwaita 1.10 sample Files window
        const launcher = new Gio.SubprocessLauncher({flags: Gio.SubprocessFlags.NONE});
        launcher.setenv('WAYLAND_DISPLAY', 'monolith-prev-0', true);
        launcher.setenv('GDK_BACKEND', 'wayland', true);
        launcher.setenv('GTK_THEME', THEME, true);
        launcher.setenv('XDG_DATA_HOME', \`\${RUNDIR}/data\`, true);
        launcher.setenv('XDG_CONFIG_HOME', \`\${RUNDIR}/config\`, true);
        const proc = launcher.spawnv(['python3', APP_PY, VARIANT]);
        await sleep(1600);

        // Position the GTK window snugly on the left so Quick Settings floats gently over its right edge
        for (const actor of global.get_window_actors()) {
            const mw = actor.get_meta_window();
            if (mw && mw.get_window_type() === 0)
                mw.move_frame(false, 18, 44);
        }

        // Open real Quick Settings panel on the top-right
        qs.menu.open(false);
        await sleep(300);

        // Show real GNOME Shell 51 "Speakers" Volume OSD on the bottom-left
        Main.osdWindowManager.showAll(
            Gio.ThemedIcon.new('audio-volume-medium-symbolic'),
            'Speakers',
            0.52,
            1.0
        );
        await sleep(200);
        const osd = Main.osdWindowManager._osdWindows?.[0];
        if (osd) {
            osd.translation_x = -205;
            osd.translation_y = 26;
        }
        await sleep(350);

        await grab(RAW_PNG);
        qs.menu.close(false);
        proc.force_exit();
        await sleep(150);
        global.context.terminate();
    }

    disable() {}
}
EXTJS

  (
    export XDG_RUNTIME_DIR="$rundir"
    export XDG_CONFIG_HOME="$rundir/config"
    export XDG_DATA_HOME="$rundir/data"
    export XDG_CACHE_HOME="$rundir/cache"
    export GSETTINGS_BACKEND=keyfile
    unset DISPLAY WAYLAND_DISPLAY

    dbus-run-session -- bash -c '
      export DBUS_SYSTEM_BUS_ADDRESS="$DBUS_SESSION_BUS_ADDRESS"
      timeout 25 gnome-shell --headless --wayland --no-x11 \
        --wayland-display monolith-prev-0 \
        --virtual-monitor "'"${WIDTH}x${HEIGHT}"'"
    ' >"$rundir/shell.log" 2>&1 || true
  )

  if [ ! -f "$raw_png" ]; then
    echo "error: failed to capture $out_name.png; shell log:" >&2
    tail -n 30 "$rundir/shell.log" >&2 || true
    exit 1
  fi

  # Round outer preview frame corners cleanly (rx=16) and strip metadata
  magick "$raw_png" \
    \( +clone -alpha extract -draw "fill black polygon 0,0 0,16 16,0 fill white circle 16,16 16,0" \
       \( +clone -flip \) -compose Multiply -composite \
       \( +clone -flop \) -compose Multiply -composite \) \
    -alpha off -compose CopyOpacity -composite -strip "$out/$out_name.png"

  rm -rf "$rundir"
  trap - RETURN
  printf '  %-26s %s\n' "$out_name.png" "$(du -h "$out/$out_name.png" | cut -f1)"
}

echo "capturing live previews:"
capture_variant light Monolith      monolith
capture_variant dark  Monolith-dark monolith-dark
