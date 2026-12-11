#!/usr/bin/env bash
# Build release archives from assembled theme trees
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
themes="$root/build/themes"
dist="$root/dist"
version="$(tr -d '[:space:]' < "$root/VERSION")"

[ -d "$themes" ] || { echo "error: build/themes missing, run tools/build.sh" >&2; exit 1; }

rm -rf "$dist"
mkdir -p "$dist"

stage="$dist/Monolith-$version"
mkdir -p "$stage"
cp -r "$themes" "$stage/themes"
[ -d "$root/build/schemes" ] && cp -r "$root/build/schemes" "$stage/schemes"
[ -d "$root/build/icons" ] && cp -a "$root/build/icons" "$stage/icons"
sed "s|@VERSION@|$version|g" "$root/src/README.dist.md" > "$stage/README.md"
chmod 644 "$stage/README.md"
install -m644 "$root/LICENSE" "$stage/LICENSE"

tar -C "$dist" -cJf "$dist/Monolith-$version.tar.xz" "Monolith-$version"
( cd "$dist" && zip -qr "Monolith-$version.zip" "Monolith-$version" )
rm -rf "$stage"

( cd "$dist" && sha256sum ./*.tar.xz ./*.zip | sed 's|\./||' > SHA256SUMS )

echo "archives in dist/"
for f in "$dist"/*; do
  printf '  %-28s %s\n' "$(basename "$f")" "$(du -h "$f" | cut -f1)"
done
