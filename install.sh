#!/usr/bin/env bash
# Monolith installer and theme manager
#
# Modes (selected by argv0):
#   curl -fsSL https://raw.githubusercontent.com/ztrahmet/gnome-theme-monolith/main/install.sh | bash
#     Non-interactive install or update, plus installs monolith-theme in ~/.local/bin
#   monolith-theme
#     Interactive CLI manager (switch variant, editor schemes, Flatpak, update, uninstall)
#
# Flags:
#   --install [Variant] install or update, then apply Monolith or Monolith-dark
#   --uninstall         remove everything and revert
#   --transparency      enable blurred glass chrome (default)
#   --no-transparency   use opaque chrome without blur
#   --flatpak           grant Flatpak apps access
#   --no-flatpak        revoke Flatpak access
#   --schemes [Scheme]  apply Monolith editor scheme to GtkSourceView apps
#   --no-schemes        reset editor apps to their default scheme
#   --status            show active theme and configuration
#
# Environment:
#   MONOLITH_VERSION      install a specific tag instead of latest
#   MONOLITH_THEME        variant to select (Monolith or Monolith-dark)
#   MONOLITH_ARCHIVE      install from a local archive instead of downloading
#   MONOLITH_FLATPAK      1 to grant Flatpak access, 0 to skip
#   MONOLITH_TRANSPARENCY 1 for glass chrome (default), 0 for opaque chrome
set -uo pipefail

REPO="ztrahmet/gnome-theme-monolith"
RAW_URL="https://raw.githubusercontent.com/$REPO/main/install.sh"
dest="${XDG_DATA_HOME:-$HOME/.local/share}/themes"
config="${XDG_CONFIG_HOME:-$HOME/.config}"
overlay="$config/gtk-4.0/gtk.css"
ICONS_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/icons"
SCHEMES_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/gtksourceview-5/styles"
SCHEMES_DIR_4="${XDG_DATA_HOME:-$HOME/.local/share}/gtksourceview-4/styles"
SCHEMES_DIR_3="${XDG_DATA_HOME:-$HOME/.local/share}/gtksourceview-3.0/styles"
PTYXIS_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/org.gnome.Ptyxis/palettes"

# GtkSourceView apps as schema:key (missing schemas are skipped)
SCHEME_APPS="
org.gnome.TextEditor:style-scheme
org.gnome.builder.editor:style-scheme-name
org.gnome.gedit.preferences.editor:scheme
org.gnome.meld:style-scheme
org.gnome.gnome-latex.preferences.editor:scheme
org.gnome.gitg.preferences.view.files:style-scheme
org.gnome.Devhelp.state.main.content:style-scheme
org.gnome.sourceview.preferences:style-scheme
"

if [ -d "$HOME/bin" ] && [ ! -d "$HOME/.local/bin" ]; then bindir="$HOME/bin"
else bindir="$HOME/.local/bin"; fi
manager="$bindir/monolith-theme"

self="${BASH_SOURCE[0]:-}"
here="$(cd "$(dirname "${self:-$PWD}")" 2>/dev/null && pwd || echo "$PWD")"

case "$(basename "${0:-bash}")" in
  monolith-theme) ROLE=manager ;;
  *)              ROLE=bootstrap ;;
esac

assume_yes=0
work=""
themes_src=""
manager_ok=0

# Terminal output
if [ -t 1 ]; then
  B=$'\e[1m'; D=$'\e[2m'; R=$'\e[0m'; INV=$'\e[7m'
  GRN=$'\e[32m'; YEL=$'\e[33m'; RED=$'\e[31m'; CYN=$'\e[36m'
else
  B=""; D=""; R=""; INV=""; GRN=""; YEL=""; RED=""; CYN=""
fi
hide() { [ -t 1 ] && printf '\e[?25l'; }
show() { [ -t 1 ] && printf '\e[?25h'; }

TTY=""
if [ -t 0 ]; then TTY="/dev/stdin"
elif [ -r /dev/tty ] && [ -t 1 ]; then TTY="/dev/tty"
fi

# Save and restore stty state in case read -rsn1 is interrupted
TTY_STATE=""
[ -n "$TTY" ] && TTY_STATE="$(stty -g <"$TTY" 2>/dev/null || true)"
cleanup() {
  show
  [ -n "$TTY_STATE" ] && [ -n "$TTY" ] && stty "$TTY_STATE" <"$TTY" 2>/dev/null || true
  [ -n "$work" ] && rm -rf "$work"
  rm -rf "${dest:?}"/.Monolith*.incoming.$$ 2>/dev/null
  return 0
}
on_interrupt() {
  cleanup
  printf '\n  %sCancelled - nothing further was changed.%s\n' "$D" "$R"
  exit 130
}
trap on_interrupt INT TERM
trap cleanup EXIT

ok()   { printf '  %s+%s %s\n' "$GRN" "$R" "$1"; }
warn() { printf '  %s!%s %s\n' "$YEL" "$R" "$1"; }
err()  { printf '  %sx%s %s\n' "$RED" "$R" "$1"; }
die()  { err "$1"; exit 1; }
step() { printf '\n%s%s%s\n' "$B" "$1" "$R"; }

# Interactive widgets
CHOICE=""
menu() {
  local prompt="$1"; shift
  local -a items=("$@")
  local n=${#items[@]} cur=0 i label desc key

  if [ -z "$TTY" ]; then CHOICE="${items[0]%%|*}"; return 0; fi

  printf '\n%s%s%s\n' "$B" "$prompt" "$R"
  hide
  while true; do
    for i in "${!items[@]}"; do
      label="${items[$i]%%|*}"; desc="${items[$i]#*|}"
      if [ "$i" -eq "$cur" ]; then
        printf '\e[2K  %s> %-18s%s %s%s%s\n' "$CYN" "$label" "$R" "$D" "$desc" "$R"
      else
        printf '\e[2K    %-18s %s%s%s\n' "$label" "$D" "$desc" "$R"
      fi
    done
    IFS= read -rsn1 key <"$TTY"
    case "$key" in
      $'\e') IFS= read -rsn2 -t 0.05 key <"$TTY"
             case "$key" in
               '[A') cur=$(( (cur - 1 + n) % n )) ;;
               '[B') cur=$(( (cur + 1) % n )) ;;
             esac ;;
      k) cur=$(( (cur - 1 + n) % n )) ;;
      j) cur=$(( (cur + 1) % n )) ;;
      "") break ;;
      q) cleanup; echo; exit 0 ;;
    esac
    printf '\e[%dA' "$n"
  done
  show
  CHOICE="${items[$cur]%%|*}"
}

confirm() {
  local q="$1" def="${2:-y}" cur key
  [ "$def" = "y" ] && cur=0 || cur=1
  [ "$assume_yes" -eq 1 ] && return 0
  if [ -z "$TTY" ]; then [ "$def" = "y" ]; return $?; fi

  printf '\n%s%s%s\n' "$B" "$q" "$R"
  hide
  while true; do
    if [ "$cur" -eq 0 ]; then
      printf '\e[2K  %s  Yes  %s   %s  No  %s\n' "$INV" "$R" "$D" "$R"
    else
      printf '\e[2K  %s  Yes  %s   %s  No  %s\n' "$D" "$R" "$INV" "$R"
    fi
    IFS= read -rsn1 key <"$TTY"
    case "$key" in
      $'\e') IFS= read -rsn2 -t 0.05 key <"$TTY"
             case "$key" in '[C'|'[B') cur=1 ;; '[D'|'[A') cur=0 ;; esac ;;
      h) cur=0 ;; l) cur=1 ;;
      y|Y) cur=0; break ;;
      n|N) cur=1; break ;;
      "") break ;;
    esac
    printf '\e[1A'
  done
  show
  [ "$cur" -eq 0 ]
}

# Helpers
scheme_now() {
  case "$(gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null)" in
    "'default'"|"'prefer-light'") echo light ;;
    *)                            echo dark ;;
  esac
}

auto_variant() {
  [ "$(scheme_now)" = light ] && echo "Monolith" || echo "Monolith-dark"
}

installed_themes() {
  local d
  for d in "$dest/Monolith" "$dest/Monolith-dark"; do
    [ -d "$d" ] && printf '%s/\n' "$d"
  done
}
is_installed() { [ -n "$(installed_themes)" ]; }

REQUIRED_FILES="index.theme LICENSE.adw-gtk3 gtk-3.0/gtk.css gtk-3.0/gtk-dark.css gtk-3.0/assets gtk-4.0/gtk.css gtk-4.0/gtk-dark.css gtk-4.0/assets gtk-4.0/libadwaita.css gtk-4.0/libadwaita-solid.css gnome-shell/gnome-shell.css"
incomplete_themes() {
  local tree f
  for tree in $(installed_themes); do
    for f in $REQUIRED_FILES; do
      [ -e "$tree/$f" ] || { basename "$tree"; break; }
    done
  done
}

preflight() {
  if [ "$(id -u)" -eq 0 ]; then
    err "Running as root. This installs into your own home directory:"
    printf '    %sre-run as your normal user, without sudo.%s\n' "$D" "$R"
    exit 1
  fi
  if ! gsettings writable org.gnome.shell.extensions.user-theme name >/dev/null 2>&1; then
    warn "User Themes extension not detected; the Shell theme cannot be applied."
    printf '    %sInstall it from extensions.gnome.org, then run this again.%s\n' "$D" "$R"
  fi
  command -v gnome-shell >/dev/null || warn "GNOME Shell not found; is this a GNOME session?"
}

fetch() {
  if command -v curl >/dev/null; then curl -fsSL --retry 2 -o "$2" "$1" 2>/dev/null
  else wget -qO "$2" "$1" 2>/dev/null; fi
}

# Source resolution: explicit archive -> local checkout -> latest GitHub release
resolve_source() {
  [ -n "$themes_src" ] && return 0

  local archive=""
  if [ -n "${MONOLITH_ARCHIVE:-}" ]; then
    [ -f "$MONOLITH_ARCHIVE" ] || die "MONOLITH_ARCHIVE is not a file: $MONOLITH_ARCHIVE"
    archive="$MONOLITH_ARCHIVE"
    step "Using local archive"; ok "$(basename "$archive")"
  else
    for candidate in "$here/themes" "$here/build/themes"; do
      if [ -d "$candidate" ]; then themes_src="$candidate"; ok "using themes in $candidate"; return 0; fi
    done
    command -v tar >/dev/null || die "tar is required."
    command -v curl >/dev/null || command -v wget >/dev/null || die "curl or wget is required."

    step "Fetching"
    local tag="${MONOLITH_VERSION:-}" version url
    work="${work:-$(mktemp -d)}"
    if [ -z "$tag" ]; then
      # Fall back to /releases when only pre-releases exist
      fetch "https://api.github.com/repos/$REPO/releases/latest" "$work/rel.json" \
        || fetch "https://api.github.com/repos/$REPO/releases" "$work/rel.json" \
        || die "Could not reach GitHub. Check your connection, or set MONOLITH_VERSION."
      tag="$(sed -n 's/.*"tag_name" *: *"\([^"]*\)".*/\1/p' "$work/rel.json" | head -1)"
      [ -n "$tag" ] || die "No release found for $REPO. Set MONOLITH_VERSION to pick one."
    fi
    version="${tag#v}"
    ok "release $tag"

    url="https://github.com/$REPO/releases/download/$tag/Monolith-$version.tar.xz"
    fetch "$url" "$work/monolith.tar.xz" || die "Download failed: $url"
    archive="$work/monolith.tar.xz"

    if fetch "https://github.com/$REPO/releases/download/$tag/SHA256SUMS" "$work/SHA256SUMS" 2>/dev/null \
       && command -v sha256sum >/dev/null; then
      local expected actual
      expected="$(awk -v f="Monolith-$version.tar.xz" '$2 == f || $2 == "*"f {print $1}' "$work/SHA256SUMS" | head -1)"
      actual="$(sha256sum "$archive" | cut -d' ' -f1)"
      [ -n "$expected" ] && [ "$expected" != "$actual" ] \
        && die "Checksum mismatch; the download is corrupt. Try again."
      [ -n "$expected" ] && ok "checksum verified"
    else
      warn "no checksum published; skipping verification"
    fi
  fi

  work="${work:-$(mktemp -d)}"
  tar -xf "$archive" -C "$work" || die "The archive could not be unpacked."
  themes_src="$(find "$work" -maxdepth 3 -type d -name themes | head -1)"
  [ -n "$themes_src" ] || die "The archive contains no themes directory."
  ok "$(find "$themes_src" -maxdepth 1 -mindepth 1 -type d | wc -l) themes ready"
}

# Actions
install_themes() {
  resolve_source || return 1
  step "Installing themes"

  local -a found=()
  for tree in "$themes_src"/*/; do
    [ -f "$tree/index.theme" ] && found+=("$tree")
  done
  [ ${#found[@]} -gt 0 ] || { err "$themes_src holds no usable themes."; return 1; }

  mkdir -p "$dest" || { err "Cannot write to $dest"; return 1; }
  rm -rf "${dest:?}"/.Monolith*.incoming.* 2>/dev/null

  # Stage each theme before swapping into place
  local n=0 name staging
  for tree in "${found[@]}"; do
    name="$(basename "$tree")"
    staging="$dest/.$name.incoming.$$"
    rm -rf "$staging"
    if ! cp -r "$tree" "$staging" 2>/dev/null; then
      rm -rf "$staging"; err "Could not copy $name; left the existing one alone."; return 1
    fi
    rm -rf "${dest:?}/$name"
    mv "$staging" "$dest/$name"
    n=$((n + 1))
  done
  ok "$n themes -> $dest"
}

transparency_enabled() {
  case "${MONOLITH_TRANSPARENCY:-}" in
    1|on|true)   return 0 ;;
    0|off|false) return 1 ;;
  esac
  if [ -L "$overlay" ] && [[ "$(readlink "$overlay")" == */libadwaita-solid.css ]]; then
    return 1
  fi
  return 0
}

overlay_file() {
  if transparency_enabled; then echo "libadwaita.css"
  else echo "libadwaita-solid.css"; fi
}

link_overlay() {
  local variant="$1" file src label
  file="$(overlay_file)"
  src="$dest/$variant/gtk-4.0/$file"
  [ -f "$src" ] || return 1
  mkdir -p "$config/gtk-4.0"
  if [ -e "$overlay" ] && [ ! -L "$overlay" ]; then
    warn "$overlay already exists and is not ours"
    if [ ! -e "$overlay.before-monolith" ]; then
      if confirm "Back it up and replace it?" y; then
        mv "$overlay" "$overlay.before-monolith"
        ok "Saved original as $(basename "$overlay").before-monolith"
      else
        warn "libadwaita apps will stay unthemed"
        return 0
      fi
    else
      rm -f "$overlay"
    fi
  fi
  ln -sfn "$src" "$overlay"
  if [ "$file" = "libadwaita-solid.css" ]; then
    label="GTK 4 overlay linked (opaque chrome, follows light/dark setting)"
  else
    label="GTK 4 overlay linked (glass chrome, follows light/dark setting)"
  fi
  ok "$label"
}

active_overlay_variant() {
  if [ -L "$overlay" ]; then
    case "$(readlink "$overlay")" in
      */themes/Monolith-dark/*) echo "Monolith-dark"; return ;;
      */themes/Monolith/*)      echo "Monolith"; return ;;
    esac
  fi
  default_theme
}

apply_transparency() {
  local mode="$1" variant
  step "Transparency"
  is_installed || { err "Monolith is not installed."; return 1; }
  variant="$(active_overlay_variant)"
  [ -d "$dest/$variant" ] || { err "$variant is not installed."; return 1; }
  if [ "$mode" = "off" ]; then
    MONOLITH_TRANSPARENCY=0 link_overlay "$variant" \
      || { err "Opaque overlay missing in $variant; re-run install to update."; return 1; }
  else
    MONOLITH_TRANSPARENCY=1 link_overlay "$variant" \
      || { err "Glass overlay missing in $variant; re-run install to update."; return 1; }
  fi
  unset MONOLITH_TRANSPARENCY
  printf '\n  %sRestart running GTK apps to pick up the change.%s\n' "$D" "$R"
}

apply_theme() {
  local variant="$1"
  step "Selecting $variant"
  if [ ! -d "$dest/$variant" ]; then
    err "$variant is not installed."
    local avail
    avail="$(installed_themes | xargs -r -n1 basename | tr '\n' ' ')"
    [ -n "$avail" ] && printf '    %savailable: %s%s\n' "$D" "$avail" "$R"
    return 1
  fi

  gsettings set org.gnome.desktop.interface gtk-theme "$variant" 2>/dev/null \
    && ok "GTK 3 theme set" || warn "Could not set gtk-theme"

  local want_scheme cur_scheme
  case "$variant" in
    *-dark) want_scheme="prefer-dark" ;;
    *)      want_scheme="default" ;;
  esac
  cur_scheme="$(gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null | tr -d "'")"
  if { [ "$want_scheme" = "prefer-dark" ] && [ "$cur_scheme" != "prefer-dark" ]; } || \
     { [ "$want_scheme" = "default" ] && [ "$cur_scheme" = "prefer-dark" ]; }; then
    gsettings set org.gnome.desktop.interface color-scheme "$want_scheme" 2>/dev/null \
      && ok "Desktop color scheme synced ($want_scheme)" || true
  fi

  if gsettings writable org.gnome.shell.extensions.user-theme name >/dev/null 2>&1; then
    gsettings set org.gnome.shell.extensions.user-theme name "$variant"
    ok "Shell theme set"
  else
    warn "Shell theme skipped (User Themes extension not installed)"
  fi

  apply_icons
  link_overlay "$variant" || true
  printf '\n  %sRestart running GTK apps to pick up the change.%s\n' "$D" "$R"
}

flatpak_support() {
  local enable="$1"
  step "Flatpak"
  command -v flatpak >/dev/null || { warn "flatpak not installed; nothing to do."; return 0; }

  if [ "$enable" = "off" ]; then
    flatpak override --user --nofilesystem=xdg-data/themes \
                            --nofilesystem=xdg-data/icons \
                            --nofilesystem=xdg-data/gtksourceview-5 \
                            --nofilesystem=xdg-data/gtksourceview-4 \
                            --nofilesystem=xdg-data/gtksourceview-3.0 \
                            --nofilesystem=xdg-data/org.gnome.Ptyxis \
                            --nofilesystem=xdg-config/gtk-4.0 \
                            --nofilesystem=xdg-config/gtk-3.0 2>/dev/null
    [ -d "$HOME/.themes" ] && flatpak override --user --nofilesystem="$HOME/.themes" 2>/dev/null
    ok "Sandbox access revoked"
    return 0
  fi

  flatpak override --user --filesystem=xdg-data/themes:ro \
                          --filesystem=xdg-data/icons:ro \
                          --filesystem=xdg-data/gtksourceview-5:ro \
                          --filesystem=xdg-data/gtksourceview-4:ro \
                          --filesystem=xdg-data/gtksourceview-3.0:ro \
                          --filesystem=xdg-data/org.gnome.Ptyxis:ro \
                          --filesystem=xdg-config/gtk-4.0:ro \
                          --filesystem=xdg-config/gtk-3.0:ro 2>/dev/null \
    && ok "Granted read-only access to themes, icons, schemes, and GTK config" \
    || { err "Could not set overrides; run as your user, without sudo."; return 1; }
  [ -d "$HOME/.themes" ] && flatpak override --user --filesystem="$HOME/.themes:ro" 2>/dev/null \
    && ok "~/.themes also shared"
  printf '    %sRestart Flatpak apps for this to take effect.%s\n' "$D" "$R"
}

scheme_for() {
  case "$1" in
    *-dark) echo Monolith-dark ;;
    *)      echo Monolith ;;
  esac
}

schemes_installed() { [ -e "$SCHEMES_DIR/Monolith.xml" ]; }

install_payload() {
  install_themes || return 1
  install_icons "$(dirname "$themes_src")/icons"
  install_schemes "$(dirname "$themes_src")/schemes"
  schemes_installed && adopt_schemes "$(scheme_for "$(default_theme)")"
  return 0
}

icons_installed() { [ -d "$ICONS_DIR/Monolith" ]; }

install_icons() {
  [ -d "$1/Monolith" ] || return 0
  mkdir -p "$ICONS_DIR" || { warn "Could not create $ICONS_DIR"; return 0; }
  rm -rf "$ICONS_DIR/Monolith"
  # -a preserves folder-open symlink
  cp -a "$1/Monolith" "$ICONS_DIR/" 2>/dev/null \
    || { warn "Could not install the icon theme."; return 0; }
  ok "icon theme -> $ICONS_DIR/Monolith"
}

apply_icons() {
  icons_installed || return 0
  gsettings set org.gnome.desktop.interface icon-theme Monolith 2>/dev/null \
    && ok "Icon theme set" || warn "Could not set icon-theme"
}

remove_icons() {
  case "$(gsettings get org.gnome.desktop.interface icon-theme 2>/dev/null | tr -d "'")" in
    Monolith) gsettings reset org.gnome.desktop.interface icon-theme 2>/dev/null ;;
  esac
  rm -rf "$ICONS_DIR/Monolith"
}

install_schemes() {
  [ -d "$1" ] || return 0
  mkdir -p "$SCHEMES_DIR" || { warn "Could not create $SCHEMES_DIR"; return 0; }
  cp -f "$1"/Monolith*.xml "$SCHEMES_DIR/" 2>/dev/null \
    || { warn "Could not install the editor schemes."; return 0; }
  ok "editor schemes (GtkSourceView 5) -> $SCHEMES_DIR"
  if [ -d "$1/gtksourceview-4" ]; then
    mkdir -p "$SCHEMES_DIR_4" "$SCHEMES_DIR_3" 2>/dev/null || true
    cp -f "$1/gtksourceview-4"/Monolith*.xml "$SCHEMES_DIR_4/" 2>/dev/null \
      && ok "editor schemes (GtkSourceView 4) -> $SCHEMES_DIR_4" \
      || warn "Could not install GtkSourceView 4 editor schemes."
    cp -f "$1/gtksourceview-4"/Monolith*.xml "$SCHEMES_DIR_3/" 2>/dev/null || true
  fi
  if [ -f "$1/ptyxis/Monolith.palette" ]; then
    mkdir -p "$PTYXIS_DIR" 2>/dev/null || true
    cp -f "$1/ptyxis/Monolith.palette" "$PTYXIS_DIR/Monolith.palette" 2>/dev/null \
      && ok "terminal palette (Ptyxis) -> $PTYXIS_DIR" \
      || warn "Could not install Ptyxis terminal palette."
  fi
}

ptyxis_profiles() {
  local raw def uuids="" u
  gsettings list-keys org.gnome.Ptyxis >/dev/null 2>&1 || return 0
  def="$(gsettings get org.gnome.Ptyxis default-profile-uuid 2>/dev/null | tr -d "'")"
  raw="$(gsettings get org.gnome.Ptyxis profile-uuids 2>/dev/null | tr -d "[]'," | sed 's/^@as *//')"
  for u in $def $raw; do
    [ -n "$u" ] || continue
    case " $uuids " in *" $u "*) ;; *) uuids="$uuids $u" ;; esac
  done
  printf '%s' "${uuids# }"
}

each_scheme_app() {
  local action="$1" id="${2:-}" entry schema key cur n=0 uuid path
  for entry in $SCHEME_APPS; do
    schema="${entry%%:*}"; key="${entry#*:}"
    gsettings writable "$schema" "$key" >/dev/null 2>&1 || continue
    cur="$(gsettings get "$schema" "$key" 2>/dev/null | tr -d "'")"
    case "$action" in
      set)   gsettings set "$schema" "$key" "$id" 2>/dev/null && n=$((n + 1)) ;;
      adopt) case "$cur" in Adwaita|Adwaita-dark)
               gsettings set "$schema" "$key" "$id" 2>/dev/null && n=$((n + 1)) ;; esac ;;
      reset) case "$cur" in Monolith*)
               gsettings reset "$schema" "$key" 2>/dev/null && n=$((n + 1)) ;; esac ;;
    esac
  done
  for uuid in $(ptyxis_profiles); do
    path="org.gnome.Ptyxis.Profile:/org/gnome/Ptyxis/Profiles/$uuid/"
    gsettings writable "$path" palette >/dev/null 2>&1 || continue
    cur="$(gsettings get "$path" palette 2>/dev/null | tr -d "'")"
    case "$action" in
      set)   gsettings set "$path" palette Monolith 2>/dev/null && n=$((n + 1)) ;;
      adopt) case "$cur" in gnome|GNOME)
               gsettings set "$path" palette Monolith 2>/dev/null && n=$((n + 1)) ;; esac ;;
      reset) case "$cur" in Monolith)
               gsettings reset "$path" palette 2>/dev/null && n=$((n + 1)) ;; esac ;;
    esac
  done
  echo "$n"
}

apply_schemes() {
  local n; n="$(each_scheme_app set "$1")"
  if [ "$n" -gt 0 ]; then ok "$1 applied to $n app(s)"
  else warn "No installed app exposes an editor or terminal scheme setting."; fi
}

# Only replace untouched Adwaita/GNOME defaults; keep custom user choices
adopt_schemes() {
  local n; n="$(each_scheme_app adopt "$1")"
  [ "$n" -gt 0 ] && ok "$1 set in $n app(s) still on defaults"
  return 0
}

reset_schemes() { each_scheme_app reset >/dev/null; }

remove_schemes() {
  reset_schemes
  rm -f "$SCHEMES_DIR"/Monolith*.xml "$SCHEMES_DIR_4"/Monolith*.xml \
        "$SCHEMES_DIR_3"/Monolith*.xml "$PTYXIS_DIR/Monolith.palette" 2>/dev/null
  rmdir "$SCHEMES_DIR" 2>/dev/null || true
  rmdir "$SCHEMES_DIR_4" 2>/dev/null || true
  rmdir "$SCHEMES_DIR_3" 2>/dev/null || true
  rmdir "$PTYXIS_DIR" 2>/dev/null || true
}

install_manager() {
  mkdir -p "$bindir" || { warn "Could not create $bindir; skipping manager."; return 0; }
  if [ -n "$self" ] && [ -r "$self" ]; then
    cp "$self" "$manager" || { warn "Could not write $manager; skipping."; return 0; }
  else
    fetch "$RAW_URL" "$manager" \
      || { rm -f "$manager"; warn "Could not download manager; themes are installed regardless."; return 0; }
  fi
  chmod +x "$manager"
  manager_ok=1
  ok "manager -> $manager"
  case ":$PATH:" in
    *":$bindir:"*) ;;
    *) warn "$bindir is not on your PATH"
       printf '    %srun it as %s, or add that directory to PATH%s\n' "$D" "$manager" "$R" ;;
  esac
}

do_uninstall() {
  step "Uninstall"
  confirm "Remove all Monolith themes and revert the selection?" n || { warn "Cancelled."; return 1; }

  gsettings reset org.gnome.desktop.interface gtk-theme 2>/dev/null || true
  gsettings reset org.gnome.shell.extensions.user-theme name 2>/dev/null || true
  if [ -L "$overlay" ] && [[ "$(readlink "$overlay")" == *"/themes/Monolith/"* || "$(readlink "$overlay")" == *"/themes/Monolith-"* ]]; then
    rm -f "$overlay"; ok "Removed the GTK 4 overlay"
  fi
  [ -e "$overlay.before-monolith" ] && { mv "$overlay.before-monolith" "$overlay"; ok "Restored your previous overlay"; }
  local tree
  for tree in $(installed_themes); do
    rm -rf "$tree"; ok "Removed $(basename "$tree")"
  done
  if icons_installed; then
    remove_icons; ok "Removed the icon theme"
  fi
  if schemes_installed; then
    remove_schemes; ok "Removed the editor schemes"
  fi

  if command -v flatpak >/dev/null && [ -n "$(flatpak override --user --show 2>/dev/null)" ]; then
    if confirm "Also revoke Flatpak sandbox access to your themes?" y; then
      flatpak_support off
    else
      warn "Left the Flatpak overrides in place."
    fi
  fi

  [ -e "$manager" ] && { rm -f "$manager"; ok "Removed $manager"; }
  ok "Done."
}

show_status() {
  printf '  %-16s %s\n' "gtk-theme" "$(gsettings get org.gnome.desktop.interface gtk-theme 2>/dev/null)"
  printf '  %-16s %s\n' "shell theme" \
    "$(gsettings get org.gnome.shell.extensions.user-theme name 2>/dev/null || echo '(extension not installed)')"
  if [ -L "$overlay" ]; then
    printf '  %-16s -> %s\n' "gtk-4.0 overlay" "$(readlink "$overlay")"
    case "$(readlink "$overlay")" in
      */libadwaita-solid.css) printf '  %-16s %s\n' "transparency" "off (opaque)" ;;
      */libadwaita.css)       printf '  %-16s %s\n' "transparency" "on (glass)" ;;
    esac
  elif [ -e "$overlay" ]; then
    printf '  %-16s %s\n' "gtk-4.0 overlay" "present, not a Monolith link"
  else
    printf '  %-16s %s\n' "gtk-4.0 overlay" "none (libadwaita apps unthemed)"
  fi
  printf '  %-16s %s\n' "themes" "$(installed_themes | wc -l) installed"
  if command -v flatpak >/dev/null; then
    [ -n "$(flatpak override --user --show 2>/dev/null)" ] \
      && printf '  %-16s %s\n' "flatpak" "access granted" \
      || printf '  %-16s %s\n' "flatpak" "no access"
  fi
  if icons_installed; then
    printf '  %-16s %s\n' "icon theme" "$(gsettings get org.gnome.desktop.interface icon-theme 2>/dev/null)"
  else
    printf '  %-16s %s\n' "icon theme" "not installed"
  fi
  if schemes_installed; then
    printf '  %-16s %s\n' "editor schemes" "installed"
  else
    printf '  %-16s %s\n' "editor schemes" "not installed"
  fi
  if [ -e "$PTYXIS_DIR/Monolith.palette" ]; then
    printf '  %-16s %s\n' "ptyxis palette" "installed"
  elif command -v ptyxis >/dev/null; then
    printf '  %-16s %s\n' "ptyxis palette" "not installed"
  fi
}

default_theme() {
  local current
  [ -n "${MONOLITH_THEME:-}" ] && { echo "$MONOLITH_THEME"; return; }
  current="$(gsettings get org.gnome.desktop.interface gtk-theme 2>/dev/null | tr -d "'")"
  case "$current" in
    Monolith|Monolith-dark) echo "$current" ;;
    *)                      auto_variant ;;
  esac
}

# Bootstrap mode (non-interactive)
run_bootstrap() {
  local updating=0
  is_installed && updating=1

  if [ "$updating" -eq 1 ]; then
    printf '\n%sMonolith%s %supdating existing install%s\n' "$B" "$R" "$D" "$R"
  else
    printf '\n%sMonolith%s %smonochrome GTK and GNOME Shell theme%s\n' "$B" "$R" "$D" "$R"
  fi
  preflight

  local broken
  broken="$(incomplete_themes | tr '\n' ' ')"
  [ -n "$broken" ] && warn "incomplete install detected ($broken); replacing it"

  install_payload || exit 1
  apply_theme "$(default_theme)" || exit 1

  case "${MONOLITH_FLATPAK:-auto}" in
    1) flatpak_support on ;;
    0) ;;
    *) [ "$updating" -eq 0 ] && command -v flatpak >/dev/null && flatpak_support on ;;
  esac

  step "Manager"
  install_manager

  printf '\n  %s%s%s\n' "$GRN" "$([ "$updating" -eq 1 ] && echo Updated. || echo Installed.)" "$R"
  if [ "$manager_ok" -eq 1 ]; then
    printf '  %sRun %smonolith-theme%s%s to switch variant, editor scheme, or Flatpak access.%s\n\n' \
      "$D" "$R$B" "$R" "$D" "$R"
  else
    printf '  %sRe-run this command to update.%s\n\n' "$D" "$R"
  fi
}

# Manager mode (interactive)
transparency_flow() {
  local state="on (glass)"
  transparency_enabled || state="off (opaque)"
  menu "Transparency and blur effects are currently $state." \
    "Enable|Blurred translucent glass chrome (default)" \
    "Disable|Opaque solid chrome without blur" \
    "Back|Return without changing anything"
  case "$CHOICE" in
    Enable)  apply_transparency on ;;
    Disable) apply_transparency off ;;
  esac
}

flatpak_flow() {
  if ! command -v flatpak >/dev/null; then
    step "Flatpak"; warn "flatpak is not installed; nothing to configure."; return 0
  fi
  local state="not granted"
  [ -n "$(flatpak override --user --show 2>/dev/null)" ] && state="granted"
  menu "Flatpak sandbox access is currently $state." \
    "Enable|Let Flatpak apps read the themes and GTK config" \
    "Disable|Revoke that access again" \
    "Back|Return without changing anything"
  case "$CHOICE" in
    Enable)  flatpak_support on ;;
    Disable) flatpak_support off ;;
  esac
}

choose_theme_flow() {
  local auto
  auto="$(auto_variant)"
  menu "Which variant?" \
    "Auto|Match desktop color scheme ($auto)" \
    "Monolith|Light neutral variant" \
    "Monolith-dark|Dark neutral variant" \
    "Back|Return without changing anything"
  case "$CHOICE" in
    Auto)      apply_theme "$auto" ;;
    Monolith*) apply_theme "$CHOICE" ;;
  esac
}

scheme_flow() {
  if ! schemes_installed; then
    step "Editor scheme"; warn "Editor schemes are not installed."; return 0
  fi
  local match
  match="$(scheme_for "$(default_theme)")"
  menu "Editor style schemes for GtkSourceView apps:" \
    "Match theme|Apply $match to match the active variant" \
    "Monolith|Light neutral scheme" \
    "Monolith-dark|Dark neutral scheme" \
    "Reset|Return apps to their own default scheme" \
    "Back|Return without changing anything"
  case "$CHOICE" in
    "Match theme") apply_schemes "$match" ;;
    Monolith*)     apply_schemes "$CHOICE" ;;
    Reset)         reset_schemes; ok "Editors reset to their default scheme" ;;
  esac
}

update_flow() {
  step "Update"
  local broken
  broken="$(incomplete_themes | tr '\n' ' ')"
  if [ -n "$broken" ]; then
    warn "incomplete install: $broken"
    printf '    %sthe update will replace it%s\n' "$D" "$R"
  else
    ok "current install is complete"
  fi
  confirm "Fetch the latest release and update?" y || { warn "Cancelled."; return 0; }

  if command -v curl >/dev/null; then curl -fsSL "$RAW_URL" | bash
  elif command -v wget >/dev/null; then wget -qO- "$RAW_URL" | bash
  else err "curl or wget is required to update."; return 1; fi
}

run_manager() {
  if ! is_installed; then
    printf '\n%sMonolith%s %sis not installed%s\n' "$B" "$R" "$D" "$R"
    printf '  %sInstall it with:%s\n  curl -fsSL %s | bash\n\n' "$D" "$R" "$RAW_URL"
    exit 1
  fi

  printf '\n%sMonolith%s %stheme manager%s\n' "$B" "$R" "$D" "$R"
  while true; do
    menu "What would you like to do?" \
      "Switch variant|Choose Light, Dark, or Auto" \
      "Transparency|Toggle blurred glass or opaque chrome" \
      "Flatpak|Grant or revoke sandbox access" \
      "Editor scheme|Match GtkSourceView editors to the theme" \
      "Status|Show what is currently active" \
      "Update|Fetch and install the latest release" \
      "Uninstall|Remove everything and revert" \
      "Quit|Leave the manager"

    case "$CHOICE" in
      "Switch variant")     choose_theme_flow ;;
      Transparency)         transparency_flow ;;
      Flatpak)              flatpak_flow ;;
      "Editor scheme")      scheme_flow ;;
      Status)               step "Status"; show_status ;;
      Update)               update_flow; break ;;
      Uninstall)            do_uninstall && break ;;
      Quit)                 break ;;
    esac
  done
  echo
}

# CLI flags
case "${1:-}" in
  --install)         assume_yes=1; preflight
                     install_payload && apply_theme "${2:-$(default_theme)}"; exit $? ;;
  --uninstall)       assume_yes=1; do_uninstall; exit $? ;;
  --transparency)    apply_transparency on; exit $? ;;
  --no-transparency) apply_transparency off; exit $? ;;
  --flatpak)         flatpak_support on; exit $? ;;
  --no-flatpak)      flatpak_support off; exit $? ;;
  --schemes)         want="${2:-$(scheme_for "$(default_theme)")}"
                     [ -e "$SCHEMES_DIR/$want.xml" ] || die "Not an installed scheme: $want"
                     apply_schemes "$want"; exit $? ;;
  --no-schemes)      reset_schemes; ok "Editors reset to their default scheme"; exit 0 ;;
  --status)          show_status; exit 0 ;;
  --help|-h)         sed -n '2,26p' "${self:-$0}" 2>/dev/null | sed 's/^# \?//'; exit 0 ;;
  "")              ;;
  *)               die "Unknown option: $1 (try --help)" ;;
esac

case "$ROLE" in
  manager)   run_manager ;;
  bootstrap) run_bootstrap ;;
esac
