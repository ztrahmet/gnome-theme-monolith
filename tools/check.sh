#!/usr/bin/env bash
# QA validation suite
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
themes="$root/build/themes"
vendor="$root/vendor"

RED=$'\e[31m'; GRN=$'\e[32m'; R=$'\e[0m'
failed=0

fail() { printf '  %sx%s %s\n' "$RED" "$R" "$1" >&2; failed=1; }
ok()   { printf '  %s+%s %s\n' "$GRN" "$R" "$1"; }

# Shell syntax
for script in "$root/install.sh" "$root/tools"/*.sh; do
  [ -f "$script" ] || continue
  if bash -n "$script" 2>&1; then
    ok "$(basename "$script") parses"
  else
    fail "$(basename "$script") syntax error"
  fi
done

# ASCII-only check across tracked text sources and docs
ascii_ok=1
while IFS= read -r f; do
  [ -f "$f" ] || continue
  if LC_ALL=C grep -q '[^[:print:][:space:]]' "$f"; then
    fail "${f#$root/} contains non-ASCII characters"
    ascii_ok=0
  fi
done < <(find "$root/src" "$root/tools" "$root/docs" -type f ! -name '*.png' ! -name '*.svg'; \
         printf '%s\n' "$root/README.md" "$root/Makefile" "$root/VERSION" "$root/upstream.lock" "$root/install.sh")
[ "$ascii_ok" -eq 1 ] && ok "all text sources and docs are plain ASCII"

if [ ! -d "$themes" ] || [ -z "$(ls -A "$themes" 2>/dev/null)" ]; then
  "$root/tools/build.sh" >/dev/null
fi

# Theme completeness
EXPECTED_THEMES="Monolith Monolith-dark"
REQUIRED_FILES=(
  "index.theme"
  "LICENSE.adw-gtk3"
  "gtk-3.0/gtk.css"
  "gtk-3.0/gtk-dark.css"
  "gtk-3.0/assets"
  "gtk-4.0/gtk.css"
  "gtk-4.0/gtk-dark.css"
  "gtk-4.0/assets"
  "gtk-4.0/libadwaita.css"
  "gtk-4.0/libadwaita-solid.css"
  "gnome-shell/gnome-shell.css"
)

for t in $EXPECTED_THEMES; do
  theme_dir="$themes/$t"
  if [ ! -d "$theme_dir" ]; then
    fail "$t directory missing"
    continue
  fi

  missing=0
  for f in "${REQUIRED_FILES[@]}"; do
    if [ ! -e "$theme_dir/$f" ]; then
      fail "$t missing $f"
      missing=1
    fi
  done
  [ $missing -eq 0 ] && ok "$t is complete"

  scheme="$(sed -n 's/^X-Monolith-Scheme=//p' "$theme_dir/index.theme" | tr -d ' ')"
  if [ "$scheme" != "light" ] && [ "$scheme" != "dark" ]; then
    fail "$t has invalid X-Monolith-Scheme='$scheme' (expected light or dark)"
  fi
  if ! grep -q '^IconTheme=Monolith$' "$theme_dir/index.theme"; then
    fail "$t index.theme does not declare IconTheme=Monolith"
  fi
done

# Build markers and runtime keywords
markers_clean=1
for css in "$themes"/*/gtk-*.0/*.css "$themes"/*/gnome-shell/*.css; do
  [ -f "$css" ] || continue
  rel="${css#$themes/}"

  if grep -qE "monolith-accent" "$css"; then
    fail "$rel contains unstripped build markers"
    markers_clean=0
  fi

  if [[ "$css" == *"/gnome-shell/"* ]] && grep -qE -- "-st-accent-(color|fg-color)" "$css"; then
    fail "$rel contains unstripped -st-accent keyword"
    markers_clean=0
  fi
done
[ "$markers_clean" -eq 1 ] && ok "all stylesheets checked for build markers"

# Status colors stay native (check our own emitted CSS only)
emitted=0 status_native=1
for css in "$root/build/css"/gtk4-*.css "$root/build/css"/gtk3-overrides-*.css; do
  [ -f "$css" ] || continue
  emitted=$((emitted + 1))
  if grep -qE "@define-color (error|warning|success|destructive)_" "$css"; then
    fail "$(basename "$css") defines a status color; these must stay native"
    status_native=0
  fi
done
if [ "$emitted" -eq 0 ]; then
  fail "no emitted stylesheets in build/css to check for status colors"
elif [ "$status_native" -eq 1 ]; then
  ok "status colors left native in $emitted emitted stylesheets"
fi

# GTK 3 overrides must follow the matching adw-gtk3 base (last-wins)
check_layering() {
  local file="$1" adw="$2" label="$3" decl base_line ours_line
  decl="$(grep -m1 -o '@define-color window_bg_color [^;]*;' \
          "$vendor/adw-gtk3/$adw/gtk-3.0/gtk.css")" || decl=""
  if [ -z "$decl" ]; then
    fail "$label: cannot read window_bg_color from vendor/adw-gtk3/$adw"
    return
  fi

  base_line="$(grep -n -F -- "$decl" "$file" | head -1 | cut -d: -f1)" || base_line=""
  ours_line="$(grep -n -- '@define-color window_bg_color' "$file" | tail -1 | cut -d: -f1)" || ours_line=""

  if [ -z "$base_line" ]; then
    fail "$label does not bundle the $adw base"
  elif [ -z "$ours_line" ] || [ "$ours_line" -le "$base_line" ]; then
    fail "$label: our overrides do not follow the $adw base (base:$base_line ours:${ours_line:-none})"
  else
    ok "$label layers over $adw"
  fi
}

for t in $EXPECTED_THEMES; do
  scheme="$(sed -n 's/^X-Monolith-Scheme=//p' "$themes/$t/index.theme" | tr -d ' ')"
  if [ "$scheme" = "light" ]; then adw=adw-gtk3; else adw=adw-gtk3-dark; fi

  if [ -f "$themes/$t/gtk-3.0/gtk.css" ]; then
    check_layering "$themes/$t/gtk-3.0/gtk.css" "$adw" "$t gtk.css"
  fi
  if [ -f "$themes/$t/gtk-3.0/gtk-dark.css" ]; then
    check_layering "$themes/$t/gtk-3.0/gtk-dark.css" adw-gtk3-dark "$t gtk-dark.css"
  fi
done

# GTK 3 neutral overrides and monochrome suggested-action contrast
gtk3_ok=1
for v in light dark; do
  f="$root/build/css/gtk3-overrides-$v.css"
  for needle in "@define-color thumbnail_bg_color" "@define-color scrollbar_outline_color" "button.suggested-action:not(.flat):not(:disabled)" ".content-view:not(list) check:checked" "color: @accent_fg_color;"; do
    if ! grep -q -- "$needle" "$f"; then
      fail "gtk3-overrides-$v.css missing '$needle'"
      gtk3_ok=0
    fi
  done
done
[ "$gtk3_ok" -eq 1 ] && ok "GTK 3 overrides neutralize tinted tokens and fix suggested-action contrast"

# GNOME Shell monochrome focus rings, OSK latched keys, links, switches, and unified OSD tone
shell_ok=1
for v in light dark; do
  f="$root/build/css/shell-$v.css"
  if grep -qE 'st-(lighten\(#e4e4e4, 30%\)|darken\(#242424, 20%\))' "$f"; then
    fail "shell-$v.css contains clipped monochrome focus ring"
    shell_ok=0
  fi
  for needle in \
    ".quick-toggle-has-menu .quick-toggle-menu-button:checked" \
    ".keyboard-key.default-key:latched" \
    ".emoji-panel .keyboard-key:latched" \
    ".workspace-thumbnail-indicator" \
    ".screenshot-ui-window-selector-window:checked" \
    "#LookingGlassDebugFlags .lg-debug-flag-button .toggle-switch:checked:hover" \
    ".lg-dialog .shell-link"; do
    if ! grep -q -- "$needle" "$f"; then
      fail "shell-$v.css missing '$needle' monochrome override"
      shell_ok=0
    fi
  done
done
osd_light="$(sed -n '/\.osd-window {/,/}/p' "$root/build/css/shell-light.css" | sed -n 's/.*background-color: \([^;]*\);.*/\1/p' | head -1)"
osd_dark="$(sed -n '/\.osd-window {/,/}/p' "$root/build/css/shell-dark.css" | sed -n 's/.*background-color: \([^;]*\);.*/\1/p' | head -1)"
if [ -z "$osd_light" ] || [ "$osd_light" != "$osd_dark" ]; then
  fail "GNOME Shell OSD bg differs between light ($osd_light) and dark ($osd_dark)"
  shell_ok=0
fi
if ! grep -q 'calendar-today-light\.svg' "$root/build/css/shell-dark.css"; then
  fail "shell-dark.css missing dark calendar-today-light.svg dot override"
  shell_ok=0
fi
[ "$shell_ok" -eq 1 ] && ok "GNOME Shell focus rings, OSK keys, links, quick toggles, calendar dot, and OSD tone are consistent"

# Editor style schemes (GtkSourceView 5 + 4)
schemes="$root/build/schemes"
for id in Monolith Monolith-dark; do
  f="$schemes/$id.xml"
  f4="$schemes/gtksourceview-4/$id.xml"
  if [ ! -f "$f" ]; then
    fail "style scheme $id.xml missing"
  elif ! grep -q "<style-scheme id=\"$id\" name=" "$f"; then
    fail "$id.xml does not declare id=\"$id\" and name"
  elif grep -q 'value=""' "$f"; then
    fail "$id.xml has an empty color value"
  elif grep -qE 'value="#(1d1d20|242428|F6F5F4|DEDDDA|C0BFBC|B0AFAC|9A9996|504E55|3D3846|241F31)"' "$f"; then
    fail "$id.xml still carries an upstream tinted grey"
  elif ! grep -q 'name="accent_bg_color"' "$f" || ! grep -q 'name="headerbar_bg_color"' "$f" || ! grep -q 'name="dialog_fg_color"' "$f" || ! grep -q 'name="selection"' "$f"; then
    fail "$id.xml missing required metadata or selection styles"
  else
    ok "$id.xml (GtkSourceView 5) is complete and neutral"
  fi

  if [ ! -f "$f4" ]; then
    fail "GtkSourceView 4 style scheme $id.xml missing"
  elif grep -q '<metadata>' "$f4" || grep -q '#rgba(' "$f4"; then
    fail "GtkSourceView 4 $id.xml contains unsupported metadata or #rgba()"
  elif ! grep -q 'name="selection"' "$f4"; then
    fail "GtkSourceView 4 $id.xml missing selection style"
  else
    ok "$id.xml (GtkSourceView 4) is compatible and neutral"
  fi
done

# Ptyxis terminal palette
pp="$schemes/ptyxis/Monolith.palette"
if [ ! -f "$pp" ]; then
  fail "Ptyxis palette Monolith.palette missing"
elif ! grep -q '^Name=Monolith$' "$pp" || ! grep -q '^\[Light\]$' "$pp" || ! grep -q '^\[Dark\]$' "$pp"; then
  fail "Monolith.palette missing required sections"
elif grep -qE '#(1c1c1f|2e2e32|1d1d20|241f31|5e5c64|c0bfbc|f6f5f4)' "$pp"; then
  fail "Monolith.palette still carries a tinted upstream grey"
else
  ok "Monolith.palette (Ptyxis) is complete and neutral"
fi

# Monochrome accent invariant: accent-fg equals window-bg
for v in light dark; do
  f="$root/build/css/gtk4-$v.css"
  [ -f "$f" ] || continue
  afg="$(sed -n 's/.*--accent-fg-color: \([^;]*\);.*/\1/p' "$f" | head -1)"
  wbg="$(sed -n 's/.*--window-bg-color: \([^;]*\);.*/\1/p' "$f" | head -1)"
  if [ -n "$afg" ] && [ "$afg" = "$wbg" ]; then
    ok "$v accent foreground matches window background"
  else
    fail "$v accent-fg ($afg) does not match window-bg ($wbg)"
  fi
done

# GTK 4 island & backdrop-blur styling
if [ ! -f "$root/build/css/gtk4-style.css" ]; then
  fail "build/css/gtk4-style.css missing"
else
  style_ok=1
  for v in light dark; do
    f="$root/build/css/gtk4-$v.css"
    for tok in --standalone-color-oklab --window-shell-bg-color --window-shell-backdrop-color --island-border-color --tooltip-bg-color --osd-popover-bg-color --popover-glass-bg-color --osd-popover-glass-bg-color --tooltip-glass-bg-color --toast-glass-bg-color --floating-glass-bg-color --osd-box-glass-bg-color; do
      if ! grep -q -- "$tok:" "$f"; then
        fail "gtk4-$v.css missing $tok token"
        style_ok=0
      fi
    done
  done
  for needle in "outline-color: var(--window-outline-color);" "floating-sheet > sheet" "color-mix(in srgb, var(--accent-fg-color) 20%, transparent)" "--border-opacity: 50%;" "--monolith-popover-blur:" "--_sb-pull-l:" "--_bar-pad:" "--_col-pull:" ".osd-box" ".floating-bar" "window.osd:not(.solid-csd) popover > contents" "fullscreen > dialog-host > widget overlay-split-view > .overlay-pane"; do
    if ! grep -q -- "$needle" "$root/build/css/gtk4-style.css"; then
      fail "gtk4-style.css missing '$needle'"
      style_ok=0
    fi
  done
  if grep -qE 'rgba?\(' "$root/src/gtk-4.0/solid.scss"; then
    fail "src/gtk-4.0/solid.scss contains hardcoded rgba() instead of tokens"
    style_ok=0
  fi
  if ! grep -q -- '@media (prefers-color-scheme: light)' "$themes/Monolith-dark/gtk-4.0/gtk.css" || \
     ! grep -q -- '--standalone-color-oklab: min(l, 0.5) a b;' "$themes/Monolith-dark/gtk-4.0/gtk.css"; then
    fail "Monolith-dark/gtk-4.0/gtk.css missing live light-mode media query or oklab reset"
    style_ok=0
  fi
  for t in $EXPECTED_THEMES; do
    for rel in gtk-4.0/gtk.css gtk-4.0/gtk-dark.css; do
      f="$themes/$t/$rel"
      if grep -q 'theme/Default/Default-' "$f"; then
        fail "$t/$rel still imports legacy blue-hardcoded GTK Default theme"
        style_ok=0
      fi
    done
    for rel in gtk-4.0/gtk.css gtk-4.0/gtk-dark.css gtk-4.0/libadwaita.css; do
      f="$themes/$t/$rel"
      for needle in "backdrop-filter:" "--window-radius: 15px" "--monolith-island-radius: 10px" "--monolith-gap: 5px"; do
        if ! grep -q -- "$needle" "$f"; then
          fail "$t/$rel missing '$needle'"
          style_ok=0
        fi
      done
    done
    sf="$themes/$t/gtk-4.0/libadwaita-solid.css"
    if grep -q 'backdrop-filter:[[:space:]]*blur' "$sf"; then
      fail "$t/gtk-4.0/libadwaita-solid.css still contains backdrop-filter: blur()"
      style_ok=0
    fi
    for needle in "backdrop-filter: none" "--window-shell-bg-color: var(--sidebar-bg-color)" "--popover-glass-bg-color: var(--popover-bg-color)" "--osd-popover-glass-bg-color: var(--osd-popover-bg-color)" "--tooltip-glass-bg-color: var(--tooltip-bg-color)" "--osd-box-glass-bg-color: var(--sidebar-bg-color)" "--monolith-blur-radius: 0px"; do
      if ! grep -q -- "$needle" "$sf"; then
        fail "$t/gtk-4.0/libadwaita-solid.css missing '$needle'"
        style_ok=0
      fi
    done
  done
  [ "$style_ok" -eq 1 ] && ok "GTK 4 island & backdrop-blur styling assembled in all themes"
fi

# Read-only CLI paths (catches unbound variables bash -n misses)
for flag in --status --help; do
  if out="$("$root/install.sh" "$flag" 2>&1)"; then
    ok "install.sh $flag runs clean"
  else
    fail "install.sh $flag failed: $(printf '%s' "$out" | tail -1)"
  fi
done
if out="$("$root/tools/dev-setup.sh" --help 2>&1)"; then
  ok "dev-setup.sh --help runs clean"
else
  fail "dev-setup.sh --help failed: $(printf '%s' "$out" | tail -1)"
fi

# Icon theme directories
icons="$root/build/icons/Monolith"
if [ ! -f "$icons/index.theme" ]; then
  fail "icon theme index.theme missing"
else
  icons_ok=1
  for d in $(sed -n 's/^Directories=//p' "$icons/index.theme" | tr ',' ' '); do
    if [ ! -d "$icons/$d" ]; then
      fail "icon theme declares $d but directory is missing"; icons_ok=0
    elif [ -z "$(ls -A "$icons/$d")" ]; then
      fail "icon theme directory $d is empty"; icons_ok=0
    elif ! grep -q "^\[$d\]" "$icons/index.theme"; then
      fail "icon theme has no [$d] section"; icons_ok=0
    fi
  done
  [ "$icons_ok" -eq 1 ] && ok "icon theme directories are consistent"
fi

if [ $failed -eq 0 ]; then
  echo "all checks passed"
  exit 0
else
  echo "QA check failed" >&2
  exit 1
fi
