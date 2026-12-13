#!/usr/bin/env bash
# Local development and pre-release setup (never fetches releases from GitHub)
#
# Usage:
#   tools/dev-setup.sh [options] [Monolith|Monolith-dark]
#
# Options:
#   --variant <name>    Select variant (Monolith or Monolith-dark)
#   --archive           Package dist/ tarball, verify checksum, install from it
#   --fetch             Re-fetch vendor/ upstream sources first
#   --no-build          Reuse existing build/ (or dist/ with --archive)
#   --skip-check        Skip tools/check.sh
#   --flatpak           Force-enable Flatpak overrides
#   --no-flatpak        Skip Flatpak overrides
#   --transparency      Enable blurred glass chrome (default)
#   --no-transparency   Use opaque chrome without blur
#   --status            Show current installation status
#   --uninstall         Uninstall via local install.sh
#   -h, --help          Show this help
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
version="$(tr -d '[:space:]' < "$root/VERSION")"

if [ -t 1 ]; then
  B=$'\e[1m'; D=$'\e[2m'; R=$'\e[0m'
  GRN=$'\e[32m'; YEL=$'\e[33m'; RED=$'\e[31m'
else
  B=""; D=""; R=""; GRN=""; YEL=""; RED=""
fi

ok()   { printf '  %s+%s %s\n' "$GRN" "$R" "$1"; }
warn() { printf '  %s!%s %s\n' "$YEL" "$R" "$1"; }
err()  { printf '  %sx%s %s\n' "$RED" "$R" "$1" >&2; }
die()  { err "$1"; exit 1; }
step() { printf '\n%s%s%s\n' "$B" "$1" "$R"; }

usage() {
  sed -n '2,19p' "${BASH_SOURCE[0]}" | sed 's/^# \?//'
}

variant=""
use_archive=0
force_fetch=0
do_build=1
do_check=1
flatpak_mode=""
transparency_mode=""

while [ $# -gt 0 ]; do
  case "$1" in
    --variant)
      [ $# -ge 2 ] || die "--variant requires an argument (Monolith or Monolith-dark)"
      variant="$2"; shift 2 ;;
    --archive|--dist)
      use_archive=1; shift ;;
    --fetch)
      force_fetch=1; shift ;;
    --no-build)
      do_build=0; shift ;;
    --skip-check)
      do_check=0; shift ;;
    --flatpak)
      flatpak_mode="1"; shift ;;
    --no-flatpak)
      flatpak_mode="0"; shift ;;
    --transparency)
      transparency_mode="1"; shift ;;
    --no-transparency)
      transparency_mode="0"; shift ;;
    --status)
      exec "$root/install.sh" --status ;;
    --uninstall)
      exec "$root/install.sh" --uninstall ;;
    -h|--help)
      usage; exit 0 ;;
    Monolith|Monolith-dark)
      variant="$1"; shift ;;
    *)
      die "Unknown option: $1 (try --help)" ;;
  esac
done

if [ -n "$variant" ] && [ "$variant" != "Monolith" ] && [ "$variant" != "Monolith-dark" ]; then
  die "Invalid variant '$variant' (expected Monolith or Monolith-dark)"
fi

if [ "$(id -u)" -eq 0 ]; then
  die "Run as your normal user, without sudo."
fi

need_vendor=0
if [ "$force_fetch" -eq 1 ] || { { [ "$do_build" -eq 1 ] || [ "$do_check" -eq 1 ]; } && [ ! -d "$root/vendor/gnome-shell" ]; }; then
  need_vendor=1
fi

check_deps() {
  local -a missing=()
  if [ "$need_vendor" -eq 1 ]; then
    command -v curl >/dev/null || missing+=(curl)
    command -v tar  >/dev/null || missing+=(tar)
  fi
  if [ "$do_build" -eq 1 ]; then
    command -v sassc >/dev/null || missing+=(sassc)
  fi
  if [ "$use_archive" -eq 1 ]; then
    command -v tar >/dev/null || missing+=(tar)
    if [ "$do_build" -eq 1 ] || [ ! -f "$root/dist/Monolith-$version.tar.xz" ]; then
      command -v zip >/dev/null || missing+=(zip)
    fi
  fi

  if [ ${#missing[@]} -gt 0 ]; then
    local list
    list="$(printf '%s\n' "${missing[@]}" | sort -u | tr '\n' ' ')"
    err "Missing required build tool(s): $list"
    printf '    %sFedora: sudo dnf install %s%s\n' "$D" "$list" "$R" >&2
    printf '    %sDebian/Ubuntu: sudo apt install %s%s\n' "$D" "$list" "$R" >&2
    printf '    %sArch: sudo pacman -S %s%s\n' "$D" "$list" "$R" >&2
    exit 1
  fi
}

printf '\n%sMonolith %s%s %slocal dev setup%s\n' "$B" "$version" "$R" "$D" "$R"
check_deps

if [ "$need_vendor" -eq 1 ]; then
  step "Fetching upstream sources"
  "$root/tools/fetch-upstream.sh"
fi

if [ "$do_build" -eq 1 ]; then
  step "Building local themes"
  "$root/tools/build.sh"
fi

if [ "$do_check" -eq 1 ]; then
  step "Running QA checks"
  "$root/tools/check.sh"
fi

archive=""
if [ "$use_archive" -eq 1 ]; then
  archive="$root/dist/Monolith-$version.tar.xz"
  if [ "$do_build" -eq 1 ] || [ ! -f "$archive" ]; then
    step "Packaging local release archive"
    "$root/tools/package.sh"
  fi
  [ -f "$archive" ] || die "Expected release archive not found: $archive"

  if [ -f "$root/dist/SHA256SUMS" ] && command -v sha256sum >/dev/null; then
    ( cd "$root/dist" && sha256sum -c SHA256SUMS --ignore-missing >/dev/null ) \
      && ok "archive checksum verified ($(basename "$archive"))" \
      || die "Archive checksum verification failed"
  fi
else
  [ -d "$root/build/themes" ] || die "build/themes missing; run without --no-build first"
fi

# Clear release env vars so install.sh strictly installs the local build
step "Installing local build (full setup + monolith-theme)"
(
  unset MONOLITH_VERSION MONOLITH_ARCHIVE
  [ -n "$archive" ]      && export MONOLITH_ARCHIVE="$archive"
  [ -n "$variant" ]      && export MONOLITH_THEME="$variant"
  [ -n "$flatpak_mode" ]      && export MONOLITH_FLATPAK="$flatpak_mode"
  [ -n "$transparency_mode" ] && export MONOLITH_TRANSPARENCY="$transparency_mode"
  exec bash "$root/install.sh"
)

printf '  %sRe-run tools/dev-setup.sh after edits, or use monolith-theme to switch variants.%s\n\n' "$D" "$R"
