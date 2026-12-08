#!/usr/bin/env bash
# Locate (or download) the SkyWater 130 nm high-density standard-cell Liberty file
# (typical corner, 25 C, 1.80 V) and print its path.
#   1. $LIBERTY if already set
#   2. $PDK_ROOT/sky130A/libs.ref/sky130_fd_sc_hd/lib/  (open_pdks / volare install)
#   3. best effort: the copy shipped with OpenROAD-flow-scripts (platforms/sky130hd)
# Note: the upstream google/skywater-pdk-libs-* repositories hold only .lib.json sources;
# a plain .lib exists after building the PDK with open_pdks / volare.
# Exit 2 (no error message on stdout) when no Liberty file can be found.
source "$(dirname "$0")/../common.sh"
name=sky130_fd_sc_hd__tt_025C_1v80.lib
if [ -n "${LIBERTY:-}" ] && [ -f "$LIBERTY" ]; then echo "$LIBERTY"; exit 0; fi
for d in "${PDK_ROOT:-}/sky130A/libs.ref/sky130_fd_sc_hd/lib" "$HOME/.volare/sky130A/libs.ref/sky130_fd_sc_hd/lib"; do
  [ -f "$d/$name" ] && { echo "$d/$name"; exit 0; }
done
dst="$BUILD/pdk/$name"; mkdir -p "$(dirname "$dst")"
if [ ! -s "$dst" ]; then
  url="https://raw.githubusercontent.com/The-OpenROAD-Project/OpenROAD-flow-scripts/master/flow/platforms/sky130hd/lib/$name"
  if ! curl -fsSL --retry 2 -o "$dst" "$url" 2>/dev/null || ! grep -q "library *(" "$dst" 2>/dev/null; then
    rm -f "$dst"
    echo "no sky130 Liberty found: set LIBERTY=<file.lib> or PDK_ROOT=<open_pdks/volare root>" >&2
    exit 2
  fi
fi
echo "$dst"
