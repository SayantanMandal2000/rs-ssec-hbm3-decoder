#!/usr/bin/env bash
# Map the four variants to sky130_fd_sc_hd (Yosys + ABC) and, if OpenSTA is installed,
# run static timing on each netlist.
#   flow/sky130/run_sky130.sh                 PERIOD_NS=5 by default
#   PERIOD_NS=4 PDK_ROOT=~/.volare flow/sky130/run_sky130.sh
source "$(dirname "$0")/../common.sh"
need yosys python3
if ! LIBERTY="$("$ROOT/flow/sky130/fetch_liberty.sh")"; then
  c_info "SKIPPED: no sky130 Liberty file (set LIBERTY or PDK_ROOT). Generic-gate synthesis is unaffected."
  echo "### sky130 mapping skipped: no Liberty file (set \`LIBERTY\` or \`PDK_ROOT\`)" | summary
  exit 0
fi
export LIBERTY
PERIOD_NS="${PERIOD_NS:-5}"; export PERIOD_NS
c_info "liberty: $LIBERTY"
CLOCK_PS=$(python3 -c "print(int($PERIOD_NS*1000))") "$ROOT/flow/synth/run_yosys.sh" || exit 1
if ! command -v sta >/dev/null 2>&1; then
  c_info "OpenSTA ('sta') not found: area reported, timing skipped. Install OpenROAD/OpenSTA or use the OpenLane flow."
  exit 0
fi
out="$BUILD/synth/yosys"; rows=""
while read -r name top params; do
  [[ -z "$name" || "$name" == \#* ]] && continue
  nl="$out/$name/netlist_lib.v"; [ -f "$nl" ] || continue
  seq=0; [[ $top == rs_ssec_decoder_ft ]] && seq=1
  NETLIST="$nl" TOP="$top" SEQ=$seq sta -no_splash -exit "$ROOT/flow/sky130/sta.tcl" > "$out/$name/sta.log" 2>&1 || true
  wns=$(grep -oE 'wns[^0-9-]*-?[0-9.]+' "$out/$name/sta.log" | grep -oE -- '-?[0-9.]+$' | head -1)
  arr=$(grep -E 'data arrival time' "$out/$name/sta.log" | head -1 | awk '{print $1}')
  c_ok "$name: data arrival ${arr:-?} ns, WNS ${wns:-?} ns @ ${PERIOD_NS} ns"
  rows+="| $name | ${arr:-–} | ${wns:-–} |\n"
done < "$ROOT/flow/synth/variants.txt"
printf "### OpenSTA, sky130_fd_sc_hd tt_025C_1v80, period %s ns\n\n| Variant | Worst data arrival (ns) | WNS (ns) |\n|---|---:|---:|\n$rows\n" "$PERIOD_NS" | tee "$out/sta_summary.md" | summary
