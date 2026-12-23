#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MESHCORE_DIR="${MESHCORE_DIR:-${ROOT_DIR}/vendor/MeshCore}"
# Optional allowlist: when it names any environment, only those are released.
TARGETS_FILE="${RELEASE_TARGETS_FILE:-${ROOT_DIR}/release-targets.txt}"
targets=""
if [ -f "$TARGETS_FILE" ]; then
  targets="$(sed -e 's/\r$//' -e 's/#.*//' -e 's/[[:space:]]//g' "$TARGETS_FILE" | grep -v '^$' || true)"
fi

is_excluded() {
  # BLE variants that do not fit on these boards. The RP2040 and Nibble
  # envs that used to sit here build again as of upstream bbb58cce
  # (v1.16.0) and were re-included after passing local test builds.
  case "$1" in
    Heltec_v2_companion_radio_ble|\
    LilyGo_TLora_V2_1_1_6_companion_radio_ble|\
    Station_G2_companion_radio_ble|\
    Tbeam_SX1262_companion_radio_ble|\
    Tbeam_SX1276_companion_radio_ble)
      return 0
      ;;
    *)
      return 1
      ;;
  esac
}

# The sed strips CR so variant files with CRLF line endings (a few exist
# upstream) match; without it their envs silently vanish from releases.
grep -rhE '^\[env:' "${MESHCORE_DIR}/variants/" \
  | sed -e 's/\r$//' \
  | sort -u \
  | grep -E '_companion_radio_(usb|ble)\]$' \
  | sed -e 's/\[env://' -e 's/\]//' \
  | while IFS= read -r env; do
      if ! is_excluded "$env"; then
        if [ -z "$targets" ] || printf '%s\n' "$targets" | grep -qxF "$env"; then
          printf '%s\n' "$env"
        fi
      fi
    done

# Every allowlisted environment must exist upstream; fail loudly instead of releasing fewer boards.
if [ -n "$targets" ]; then
  while IFS= read -r target; do
    if ! grep -rqhE "^\[env:${target}\][[:space:]]*\$" "${MESHCORE_DIR}/variants/"; then
      echo "release-targets.txt: unknown environment ${target}" >&2
      exit 1
    fi
  done <<< "$targets"
fi
