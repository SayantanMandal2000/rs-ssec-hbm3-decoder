#!/usr/bin/env bash
# Locate (or download) the SkyWater 130 nm high-density standard-cell Liberty file
# (typical corner, 25 C, 1.80 V) and print its path.
#   1. $LIBERTY if already set
#   2. $PDK_ROOT/sky130A/libs.ref/sky130_fd_sc_hd/lib/  (open_pdks / volare install)
#   3. download from the public google/skywater-pdk-libs-sky130_fd_sc_hd repository
source "$(dirname "$0")/../common.sh"
name=sky130_fd_sc_hd__tt_025C_1v80.lib
if [ -n "${LIBERTY:-}" ] && [ -f "$LIBERTY" ]; then echo "$LIBERTY"; exit 0; fi
for d in "${PDK_ROOT:-}/sky130A/libs.ref/sky130_fd_sc_hd/lib" "$HOME/.volare/sky130A/libs.ref/sky130_fd_sc_hd/lib"; do
  [ -f "$d/$name" ] && { echo "$d/$name"; exit 0; }
done
dst="$BUILD/pdk/$name"; mkdir -p "$(dirname "$dst")"
if [ ! -s "$dst" ]; then
  url="https://raw.githubusercontent.com/google/skywater-pdk-libs-sky130_fd_sc_hd/main/timing/$name"
  curl -fsSL --retry 3 -o "$dst" "$url" || { c_fail "could not download $url; set PDK_ROOT or LIBERTY" >&2; exit 1; }
fi
echo "$dst"
