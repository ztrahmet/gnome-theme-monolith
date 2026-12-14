#!/usr/bin/env bash
# Generate GtkSourceView 5/4 schemes and Ptyxis palette (neutral surfaces, native syntax/ANSI)
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
vendor="$root/vendor/gtksourceview"
css="$root/build/css"
out="$root/build/schemes"
out4="$out/gtksourceview-4"
out_ptyxis="$out/ptyxis"

[ -d "$vendor" ] || { echo "error: vendor/gtksourceview missing, run tools/fetch-upstream.sh" >&2; exit 1; }
[ -d "$css" ]    || { echo "error: build/css missing, run tools/build.sh" >&2; exit 1; }

mkdir -p "$out" "$out4" "$out_ptyxis"

ramp() { sed -n "s/.*@define-color $2 \(#[0-9a-fA-F]\{6\}\);.*/\1/p" "$css/gtk4-$1.css" | head -1; }
prop() { sed -n "s/.*--$2: \(#[0-9a-fA-F]\{6\}\);.*/\1/p" "$css/gtk4-$1.css" | head -1; }

L2="$(ramp light light_2)"; L3="$(ramp light light_3)"
L4="$(ramp light light_4)"; L5="$(ramp light light_5)"

L_WIN="$(prop light window-bg-color)"
L_VIEW="$(prop light view-bg-color)"
L_HDR="$(prop light headerbar-bg-color)"
L_SIDE="$(prop light sidebar-bg-color)"
L_POP="$(prop light popover-bg-color)"
L_DLG="$(prop light dialog-bg-color)"
L_ACC="$(prop light accent-bg-color)"
L_ACCFG="$(prop light accent-fg-color)"

D_WIN="$(prop dark window-bg-color)"
D_VIEW="$(prop dark view-bg-color)"
D_HDR="$(prop dark headerbar-bg-color)"
D_SIDE="$(prop dark sidebar-bg-color)"
D_POP="$(prop dark popover-bg-color)"
D_DLG="$(prop dark dialog-bg-color)"
D_ACC="$(prop dark accent-bg-color)"
D_ACCFG="$(prop dark accent-fg-color)"
D_ALT="$(ramp dark dark_4)"

for _v in L2 L3 L4 L5 L_WIN L_VIEW L_HDR L_SIDE L_POP L_DLG L_ACC L_ACCFG \
          D_WIN D_VIEW D_HDR D_SIDE D_POP D_DLG D_ACC D_ACCFG D_ALT; do
  [ -n "${!_v}" ] || { echo "error: could not read $_v from build/css" >&2; exit 1; }
done

# Pull neutral dark ramp from Adwaita-dark.xml (Adwaita.xml still carries tinted darks)
neutral() { sed -n "s|.*name=\"$1\"[[:space:]]*value=\"\([^\"]*\)\".*|\1|p" "$vendor/Adwaita-dark.xml" | head -1; }
recolor() { printf 's|\\(name="%s"[[:space:]]*value="\\)[^"]*"|\\1%s"|;' "$1" "$2"; }

# Write GtkSourceView 5 scheme, then derive GtkSourceView 4 compatible copy
generate() {
  local variant="$1" base="$2" id="$3" name="$4" desc="$5"
  local cprop="$6" cold="$7" cnew="$8"
  local win="$9" fg="${10}" view="${11}" hdr="${12}" side="${13}"
  local pop="${14}" dlg="${15}" acc="${16}" accfg="${17}"
  local bg="${18:-}" alt="${19:-}"

  local script=""
  script+="s|<style-scheme id=\"[^\"]*\" _name=\"[^\"]*\"|<style-scheme id=\"$id\" name=\"$name\"|;"
  script+="s|<_description>[^<]*</_description>|<description>$desc</description>|;"
  script+="s|<property name=\"$cprop\">$cold</property>|<property name=\"$cprop\">$cnew</property>|;"
  # LGPL-2.1 notice
  script+="s|\\(Copyright 2020 Christian Hergert.*\\)|\\1\\n\\n  Modified for the Monolith theme: neutral greys, editor surfaces, and complete styles.|;"
  script+="$(recolor light_3 "$L2")$(recolor light_4 "$L3")$(recolor light_5 "$L4")"
  script+="$(recolor light_6 '#b0b0b0')$(recolor light_7 "$L5")"
  local n; for n in 1 2 3 4 5; do script+="$(recolor "dark_$n" "$(neutral "dark_$n")")"; done
  [ -n "$bg" ]  && script+="$(recolor libadwaita-dark "$bg")"
  [ -n "$alt" ] && script+="$(recolor libadwaita-dark-alt "$alt")"

  local tmp_meta tmp_extra
  tmp_meta="$(mktemp)"
  tmp_extra="$(mktemp)"
  trap 'rm -f "$tmp_meta" "$tmp_extra"' RETURN

  cat > "$tmp_meta" <<EOF
    <property name="window_bg_color">$win</property>
    <property name="window_fg_color">$fg</property>
    <property name="view_bg_color">$view</property>
    <property name="view_fg_color">$fg</property>
    <property name="headerbar_bg_color">$hdr</property>
    <property name="headerbar_fg_color">$fg</property>
    <property name="sidebar_bg_color">$side</property>
    <property name="sidebar_fg_color">$fg</property>
    <property name="popover_bg_color">$pop</property>
    <property name="popover_fg_color">$fg</property>
    <property name="dialog_bg_color">$dlg</property>
    <property name="dialog_fg_color">$fg</property>
    <property name="accent_bg_color">$acc</property>
    <property name="accent_fg_color">$accfg</property>
    <property name="accent_color">$acc</property>
EOF

  if [ "$variant" = "light" ]; then
    cat > "$tmp_extra" <<'EOF'
  <!-- Extended Global Styles -->
  <style name="bracket-mismatch"           foreground="light_1" background="red_3" bold="true"/>
  <style name="misspelled-match"           underline="error" underline-color="red_3"/>
  <style name="quick-highlight"            background="#rgba(36,36,36,.10)"/>
  <style name="quick-highlight-match"      background="#rgba(36,36,36,.14)"/>
  <style name="search-shadow"              background="#rgba(0,0,0,.15)"/>
  <style name="secondary-cursor"           foreground="light_7"/>
  <style name="selection"                  background="#rgba(36,36,36,.16)"/>
  <style name="selection-unfocused"        background="#rgba(36,36,36,.09)"/>
  <style name="snippet-focus"              background="light_4" foreground="dark_5"/>

  <!-- Extended Defaults -->
  <style name="def:insertion"              underline="single"/>
  <style name="def:link-symbol"            foreground="dark_1" bold="true"/>
  <style name="def:special-constant"       foreground="violet_4"/>
  <style name="def:thematic-break"         foreground="teal_5" bold="true"/>

  <!-- GNOME Builder -->
  <style name="-Builder:added-line"        foreground="green_5"/>
  <style name="-Builder:changed-line"      foreground="orange_4"/>
  <style name="-Builder:removed-line"      foreground="red_3"/>
  <style name="-Builder:deprecated"        underline="error" underline-color="dark_1"/>
  <style name="-Builder:error"             underline="error" underline-color="red_4"/>
  <style name="-Builder:note"              underline="error" underline-color="blue_3"/>
  <style name="-Builder:warning"           underline="error" underline-color="yellow_5"/>
EOF
  else
    cat > "$tmp_extra" <<'EOF'
  <!-- Extended Global Styles -->
  <style name="bracket-mismatch"           foreground="light_1" background="red_4" bold="true"/>
  <style name="misspelled-match"           underline="error" underline-color="red_2"/>
  <style name="quick-highlight"            background="#rgba(228,228,228,.12)"/>
  <style name="quick-highlight-match"      background="#rgba(228,228,228,.16)"/>
  <style name="search-shadow"              background="#rgba(0,0,0,.4)"/>
  <style name="secondary-cursor"           foreground="dark_1"/>
  <style name="selection"                  background="#rgba(228,228,228,.20)"/>
  <style name="selection-unfocused"        background="#rgba(228,228,228,.11)"/>
  <style name="snippet-focus"              background="dark_4" foreground="light_1"/>

  <!-- Extended Defaults -->
  <style name="def:insertion"              underline="single"/>
  <style name="def:link-symbol"            foreground="light_7" bold="true"/>
  <style name="def:special-constant"       foreground="violet_2"/>
  <style name="def:thematic-break"         foreground="teal_3" bold="true"/>

  <!-- GNOME Builder -->
  <style name="-Builder:added-line"        foreground="green_3"/>
  <style name="-Builder:changed-line"      foreground="orange_2"/>
  <style name="-Builder:removed-line"      foreground="red_2"/>
  <style name="-Builder:deprecated"        underline="error" underline-color="dark_1"/>
  <style name="-Builder:error"             underline="error" underline-color="red_4"/>
  <style name="-Builder:note"              underline="error" underline-color="blue_2"/>
  <style name="-Builder:warning"           underline="error" underline-color="yellow_4"/>
EOF
  fi

  # Inject chrome metadata before </metadata> and extended styles before </style-scheme>
  sed -e "$script" "$vendor/$base" \
    | awk -v meta="$tmp_meta" -v extra="$tmp_extra" '
        /<\/metadata>/ {
          while ((getline line < meta) > 0) print line
          close(meta)
        }
        /<\/style-scheme>/ {
          print ""
          while ((getline line < extra) > 0) print line
          close(extra)
          print ""
        }
        { print }
      ' > "$out/$id.xml"
  chmod 644 "$out/$id.xml"

  # Derive GtkSourceView 4 scheme (no <metadata> block, hex colors instead of #rgba())
  if [ "$variant" = "light" ]; then
    awk '/<metadata>/,/<\/metadata>/ { next } { print }' "$out/$id.xml" \
      | sed -e 's|background="#rgba(36,36,36,\.16)"|background="light_4"|g' \
            -e 's|background="#rgba(36,36,36,\.09)"|background="light_3"|g' \
            -e 's|background="#rgba(36,36,36,\.10)"|background="light_3"|g' \
            -e 's|background="#rgba(36,36,36,\.14)"|background="light_4"|g' \
            -e 's|background="#rgba(0,0,0,\.15)"|background="light_4"|g' \
      > "$out4/$id.xml"
  else
    awk '/<metadata>/,/<\/metadata>/ { next } { print }' "$out/$id.xml" \
      | sed -e 's|background="#rgba(246,211,45,\.5)"|background="#7a6b24"|g' \
            -e 's|background="#rgba(228,228,228,\.20)"|background="dark_4"|g' \
            -e 's|background="#rgba(228,228,228,\.11)"|background="dark_5"|g' \
            -e 's|background="#rgba(228,228,228,\.12)"|background="dark_4"|g' \
            -e 's|background="#rgba(228,228,228,\.16)"|background="dark_3"|g' \
            -e 's|background="#rgba(0,0,0,\.4)"|background="dark_6"|g' \
      > "$out4/$id.xml"
  fi
  chmod 644 "$out4/$id.xml"

  rm -f "$tmp_meta" "$tmp_extra"
  trap - RETURN
  echo "  $id.xml (gtksourceview 5 + 4)"
}

echo "generating style schemes:"
generate light Adwaita.xml Monolith "Monolith" "Adwaita with Monolith neutral surfaces" \
  dark-variant Adwaita-dark Monolith-dark \
  "$L_WIN" "#333333" "$L_VIEW" "$L_HDR" "$L_SIDE" "$L_POP" "$L_DLG" "$L_ACC" "$L_ACCFG"

generate dark Adwaita-dark.xml Monolith-dark "Monolith Dark" "Adwaita Dark with Monolith neutral surfaces" \
  light-variant Adwaita Monolith \
  "$D_WIN" "#ffffff" "$D_VIEW" "$D_HDR" "$D_SIDE" "$D_POP" "$D_DLG" "$D_ACC" "$D_ACCFG" \
  "$D_VIEW" "$D_ALT"

# Generate Ptyxis terminal palette (neutral surfaces, native GNOME ANSI colors)
cat > "$out_ptyxis/Monolith.palette" <<EOF
[Palette]
Name=Monolith
Primary=true
UseSystemAccent=true

[Light]
Foreground=#242424
Background=$L_VIEW
TitlebarBackground=$L_HDR
TitlebarForeground=#242424
Cursor=#242424
Color0=#242424
Color1=#c01c28
Color2=#26a269
Color3=#a2734c
Color4=#12488b
Color5=#a347ba
Color6=#2aa1b3
Color7=#cfcfcf
Color8=#5e5e5e
Color9=#f66151
Color10=#33d17a
Color11=#e9ad0c
Color12=#2a7bde
Color13=#c061cb
Color14=#33c7de
Color15=#ffffff

[Dark]
Foreground=#ffffff
Background=$D_VIEW
TitlebarBackground=$D_HDR
TitlebarForeground=#ffffff
Cursor=#ffffff
Color0=#242424
Color1=#c01c28
Color2=#2ec27e
Color3=#f5c211
Color4=#1e78e4
Color5=#9841bb
Color6=#0ab9dc
Color7=#c0c0c0
Color8=#5e5e5e
Color9=#ed333b
Color10=#57e389
Color11=#f8e45c
Color12=#51a1ff
Color13=#c061cb
Color14=#4fd2fd
Color15=#f5f5f5
EOF
chmod 644 "$out_ptyxis/Monolith.palette"
echo "  Monolith.palette (ptyxis)"
