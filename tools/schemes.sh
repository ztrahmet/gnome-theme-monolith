#!/usr/bin/env bash
# Generate GtkSourceView schemes from upstream Adwaita (neutral surfaces, native syntax)
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
vendor="$root/vendor/gtksourceview"
css="$root/build/css"
out="$root/build/schemes"

[ -d "$vendor" ] || { echo "error: vendor/gtksourceview missing, run tools/fetch-upstream.sh" >&2; exit 1; }
[ -d "$css" ]    || { echo "error: build/css missing, run tools/build.sh" >&2; exit 1; }

mkdir -p "$out"

ramp() { sed -n "s/.*@define-color $2 \(#[0-9a-f]\{6\}\);.*/\1/p" "$css/gtk4-$1.css" | head -1; }
view() { sed -n "s/.*--view-bg-color: \(#[0-9a-f]\{6\}\);.*/\1/p" "$css/gtk4-$1.css" | head -1; }

L2="$(ramp light light_2)"; L3="$(ramp light light_3)"
L4="$(ramp light light_4)"; L5="$(ramp light light_5)"
DARK_BG="$(view dark)";     DARK_ALT="$(ramp dark dark_4)"

for _v in L2 L3 L4 L5 DARK_BG DARK_ALT; do
  [ -n "${!_v}" ] || { echo "error: could not read $_v from build/css" >&2; exit 1; }
done

# Pull neutral dark ramp from Adwaita-dark.xml (Adwaita.xml still carries tinted darks)
neutral() { sed -n "s|.*name=\"$1\"[[:space:]]*value=\"\([^\"]*\)\".*|\1|p" "$vendor/Adwaita-dark.xml" | head -1; }
recolor() { printf 's|\\(name="%s"[[:space:]]*value="\\)[^"]*"|\\1%s"|;' "$1" "$2"; }

generate() {
  local base="$1" id="$2" name="$3" cprop="$4" cold="$5" cnew="$6" bg="${7:-}" alt="${8:-}"
  local script=""
  script+="s|<style-scheme id=\"[^\"]*\" _name=\"[^\"]*\"|<style-scheme id=\"$id\" _name=\"$name\"|;"
  script+="s|<property name=\"$cprop\">$cold</property>|<property name=\"$cprop\">$cnew</property>|;"
  script+="s|<_description>[^<]*</_description>|<_description>Adwaita with Monolith's neutral surfaces</_description>|;"
  # LGPL-2.1 notice
  script+="s|\\(Copyright 2020 Christian Hergert.*\\)|\\1\\n\\n  Modified for the Monolith theme: neutral greys and editor surfaces.|;"
  script+="$(recolor light_3 "$L2")$(recolor light_4 "$L3")$(recolor light_5 "$L4")"
  script+="$(recolor light_6 '#b0b0b0')$(recolor light_7 "$L5")"
  local n; for n in 1 2 3 4 5; do script+="$(recolor "dark_$n" "$(neutral "dark_$n")")"; done
  [ -n "$bg" ]  && script+="$(recolor libadwaita-dark "$bg")"
  [ -n "$alt" ] && script+="$(recolor libadwaita-dark-alt "$alt")"
  sed -e "$script" "$vendor/$base" > "$out/$id.xml"
  chmod 644 "$out/$id.xml"
  echo "  $id.xml"
}

echo "generating style schemes:"
generate Adwaita.xml      Monolith      "Monolith"      dark-variant  Adwaita-dark Monolith-dark
generate Adwaita-dark.xml Monolith-dark "Monolith Dark" light-variant Adwaita      Monolith \
  "$DARK_BG" "$DARK_ALT"
