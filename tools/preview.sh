#!/usr/bin/env bash
# Render deterministic theme previews from compiled palette and icons
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
css="$root/build/css"
icons="$root/src/icons/scalable"
out="$root/docs/previews"

command -v magick >/dev/null || { echo "error: ImageMagick (magick) not found" >&2; exit 1; }
[ -d "$css" ] || { echo "error: build/css missing, run tools/build.sh" >&2; exit 1; }
mkdir -p "$out"

tok() { sed -n "s/.*--$2: \([^;]*\);.*/\1/p" "$css/gtk4-$1.css" | head -1; }

shelltok() {
  sed -n "/^$2/,/}/p" "$css/shell-$1.css" | sed -n "s/.*$3: \([^;}]*\).*/\1/p" \
    | head -1 | sed 's/^[[:space:]]*//;s/[[:space:]]*$//'
}

# Resolve GNOME Shell st-mix(#rrggbb, #rrggbb, N%) to a hex color for SVG
resolve_st_mix() {
  local expr="$1"
  if [[ "$expr" =~ ^st-mix\(#([0-9a-fA-F]{6}),[[:space:]]*#([0-9a-fA-F]{6}),[[:space:]]*([0-9.]+)%\)$ ]]; then
    awk -v a="${BASH_REMATCH[1]}" -v b="${BASH_REMATCH[2]}" -v p="${BASH_REMATCH[3]}" 'BEGIN {
      f = p / 100.0
      ar = strtonum("0x" substr(a, 1, 2)); ag = strtonum("0x" substr(a, 3, 2)); ab = strtonum("0x" substr(a, 5, 2))
      br = strtonum("0x" substr(b, 1, 2)); bg = strtonum("0x" substr(b, 3, 2)); bb = strtonum("0x" substr(b, 5, 2))
      printf "#%02x%02x%02x", int(ar * f + br * (1 - f) + 0.5), int(ag * f + bg * (1 - f) + 0.5), int(ab * f + bb * (1 - f) + 0.5)
    }'
  else
    printf '%s' "$expr"
  fi
}

# Inline SVG icon with prefixed ids to avoid collisions
inline() {
  local f="$1" p="$2" x="$3" y="$4" sz="$5" sc
  sc=$(awk -v s="$sz" 'BEGIN{printf "%.6f", s/128}')
  printf '<g transform="translate(%s,%s) scale(%s)">' "$x" "$y" "$sc"
  sed -e '/<?xml/d' -e 's|<svg[^>]*>||' -e 's|</svg>||' \
      -e "s|id=\"\([a-zA-Z0-9]*\)\"|id=\"$p\1\"|g" \
      -e "s|url(#\([a-zA-Z0-9]*\))|url(#$p\1)|g" \
      -e "s|xlink:href=\"#\([a-zA-Z0-9]*\)\"|xlink:href=\"#$p\1\"|g" "$f"
  printf '</g>'
}

render() {
  local v="$1" title="$2" name="$3" svg="$out/$3.svg"
  local win fg side sidefg view acc accfg shell woutline
  local spanel stoggle sfg

  win="$(tok "$v" window-bg-color)";    fg="$(tok "$v" window-fg-color)"
  side="$(tok "$v" sidebar-bg-color)";  sidefg="$(tok "$v" sidebar-fg-color)"
  view="$(tok "$v" view-bg-color)"
  acc="$(tok "$v" accent-bg-color)";    accfg="$(tok "$v" accent-fg-color)"
  shell="$(tok "$v" window-shell-bg-color)"
  woutline="$(tok "$v" window-outline-color)"
  spanel="$(shelltok "$v" '\.popup-menu-content' background-color)"
  stoggle="$(resolve_st_mix "$(shelltok "$v" '\.icon-button,' background-color)")"
  sfg="$(shelltok "$v" '\.popup-menu ' color)"

  for c in win fg side sidefg view acc accfg shell woutline spanel stoggle sfg; do
    [ -n "${!c}" ] || { echo "error: $v: could not read $c" >&2; exit 1; }
  done

  {
  cat <<EOF
<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink"
     width="1060" height="470" viewBox="0 0 1060 470">
  <defs>
    <clipPath id="win"><rect width="700" height="470" rx="15"/></clipPath>
    <linearGradient id="backdrop" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="$fg" stop-opacity=".14"/>
      <stop offset="50%" stop-color="$fg" stop-opacity=".06"/>
      <stop offset="100%" stop-color="$fg" stop-opacity=".18"/>
    </linearGradient>
  </defs>
  <g clip-path="url(#win)">
    <rect width="700" height="470" fill="url(#backdrop)"/>
    <rect width="700" height="470" fill="$shell"/>
    <rect x="180" y="46" width="515" height="419" rx="10" fill="$view"/>

    <circle cx="22" cy="24" r="5" fill="none" stroke="$sidefg" stroke-width="1.6" opacity=".8"/>
    <line x1="26" y1="28" x2="29" y2="31" stroke="$sidefg" stroke-width="1.6" opacity=".8"/>
    <rect x="71" y="20" width="38" height="9" rx="4.5" fill="$sidefg" opacity=".8"/>
    <g stroke="$sidefg" stroke-width="1.6" opacity=".8">
      <line x1="149" y1="20" x2="163" y2="20"/>
      <line x1="149" y1="24" x2="163" y2="24"/>
      <line x1="149" y1="28" x2="163" y2="28"/>
    </g>

    <rect x="6" y="191" width="168" height="32" rx="9" fill="$sidefg" opacity=".10"/>
    <g fill="$sidefg" opacity=".72">
      <rect x="20" y="66"  width="34" height="9" rx="4.5"/>
      <rect x="20" y="100" width="44" height="9" rx="4.5"/>
      <rect x="20" y="134" width="48" height="9" rx="4.5"/>
      <rect x="20" y="168" width="32" height="9" rx="4.5"/>
      <rect x="20" y="237" width="66" height="9" rx="4.5"/>
      <rect x="20" y="271" width="70" height="9" rx="4.5"/>
      <rect x="20" y="305" width="50" height="9" rx="4.5"/>
      <rect x="20" y="339" width="38" height="9" rx="4.5"/>
      <rect x="20" y="382" width="82" height="9" rx="4.5"/>
    </g>
    <rect x="20" y="203" width="52" height="9" rx="4.5" fill="$sidefg"/>
    <line x1="12" y1="188" x2="168" y2="188" stroke="$sidefg" stroke-opacity=".14"/>
    <line x1="12" y1="368" x2="168" y2="368" stroke="$sidefg" stroke-opacity=".14"/>

    <g stroke="$sidefg" stroke-width="1.8" fill="none" stroke-linecap="round" opacity=".8">
      <polyline points="204,20 198,25 204,30"/>
      <polyline points="226,20 232,25 226,30"/>
    </g>
    <rect x="254" y="9" width="302" height="32" rx="9" fill="$sidefg" opacity=".10"/>
    <rect x="274" y="21" width="34" height="9" rx="4.5" fill="$sidefg" opacity=".5"/>
    <rect x="316" y="21" width="4"  height="9" rx="2"   fill="$sidefg" opacity=".3"/>
    <rect x="328" y="21" width="48" height="9" rx="4.5" fill="$sidefg" opacity=".9"/>
    <g fill="$sidefg" opacity=".55">
      <circle cx="538" cy="19" r="1.6"/><circle cx="538" cy="25" r="1.6"/><circle cx="538" cy="31" r="1.6"/>
    </g>
    <rect x="572" y="11" width="28" height="28" rx="9" fill="$sidefg" opacity=".14"/>
    <rect x="606" y="11" width="28" height="28" rx="9" fill="$sidefg" opacity=".14"/>
    <circle cx="677" cy="23" r="12" fill="$sidefg" opacity=".14"/>
    <g stroke="$sidefg" stroke-width="1.7" stroke-linecap="round" opacity=".8">
      <line x1="673" y1="19" x2="681" y2="27"/><line x1="681" y1="19" x2="673" y2="27"/>
    </g>
EOF

  xs=(228 342 456 570); widths=(46 62 50 36)
  files=(places/folder places/folder-documents places/folder-pictures places/folder-music)
  for i in 0 1 2 3; do
    inline "$icons/${files[$i]}.svg" "g${i}_" "${xs[$i]}" 106 72
    printf '<rect x="%s" y="198" width="%s" height="9" rx="4.5" fill="%s" opacity=".7"/>' \
           "$(( ${xs[$i]} + 36 - ${widths[$i]} / 2 ))" "${widths[$i]}" "$fg"
  done

  cat <<EOF
    <rect x="1.5" y="1.5" width="697" height="467" rx="13.5" fill="none"
          stroke="$woutline"/>
  </g>
  <rect x=".5" y=".5" width="699" height="469" rx="15" fill="none"
        stroke="#000000" stroke-opacity=".08"/>

  <rect x="730" y="18" width="310" height="334" rx="22" fill="$spanel"
        stroke="$sfg" stroke-opacity=".12"/>

  <rect x="750" y="42" width="82" height="32" rx="16" fill="$stoggle"/>
  <rect x="763" y="52" width="9" height="12" rx="2" fill="$sfg" opacity=".8"/>
  <rect x="780" y="54" width="26" height="9" rx="4.5" fill="$sfg" opacity=".8"/>
  <g fill="$stoggle">
    <circle cx="888" cy="58" r="16"/><circle cx="926" cy="58" r="16"/>
    <circle cx="964" cy="58" r="16"/><circle cx="1002" cy="58" r="16"/>
  </g>
  <g fill="$sfg" opacity=".8">
    <circle cx="888" cy="58" r="6"/><circle cx="926" cy="58" r="6"/>
    <circle cx="964" cy="58" r="6"/><circle cx="1002" cy="58" r="6"/>
  </g>

  <circle cx="760" cy="103" r="7" fill="$sfg" opacity=".8"/>
  <rect x="782" y="99" width="238" height="9" rx="4.5" fill="$sfg" opacity=".22"/>
  <rect x="782" y="99" width="112" height="9" rx="4.5" fill="$acc"/>
  <circle cx="894" cy="103.5" r="10" fill="$acc"/>
  <circle cx="760" cy="140" r="7" fill="$sfg" opacity=".8"/>
  <rect x="782" y="136" width="238" height="9" rx="4.5" fill="$sfg" opacity=".22"/>
  <rect x="782" y="136" width="86" height="9" rx="4.5" fill="$acc"/>
  <circle cx="868" cy="140.5" r="10" fill="$acc"/>

EOF

  tiles=("750 176 1 26" "891 176 0 50" "750 232 0 58" "891 232 0 52"
         "750 288 1 48" "891 288 0 62")
  for tile in "${tiles[@]}"; do
    set -- $tile; tx="$1"; ty="$2"; on="$3"; lw="$4"
    if [ "$on" = 1 ]; then bg="$acc"; ink="$accfg"; op="1"; else bg="$stoggle"; ink="$sfg"; op=".8"; fi
    printf '<rect x="%s" y="%s" width="129" height="44" rx="22" fill="%s"/>' "$tx" "$ty" "$bg"
    printf '<circle cx="%s" cy="%s" r="8" fill="%s" opacity="%s"/>' \
           "$((tx + 24))" "$((ty + 22))" "$ink" "$op"
    printf '<rect x="%s" y="%s" width="%s" height="9" rx="4.5" fill="%s" opacity="%s"/>' \
           "$((tx + 42))" "$((ty + 18))" "$lw" "$ink" "$op"
  done
  printf '</svg>\n'
  } > "$svg"

  magick -background none "$svg" -strip "$out/$name.png"
  rm -f "$svg"
  printf '  %-26s %s\n' "$name.png" "$(du -h "$out/$name.png" | cut -f1)"
}

echo "rendering previews:"
render light "Monolith"      monolith
render dark  "Monolith Dark" monolith-dark
