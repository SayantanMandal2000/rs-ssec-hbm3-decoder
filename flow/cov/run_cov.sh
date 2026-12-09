#!/usr/bin/env bash
# Code coverage of the RTL with Verilator: every testbench of sim/regress.list is built
# with --coverage (line + toggle), run, and the results are merged into one report.
#   flow/cov/run_cov.sh
# Outputs in build/cov/: <tb>.dat, merged.dat, coverage.info (rtl/ only), annotated/ (RTL
# with hit counts, %000000 = never exercised), html/ (if lcov's genhtml is installed),
# summary.md. MIN_LINE=<pct> fails the run below that line coverage.
source "$(dirname "$0")/../common.sh"
need verilator verilator_coverage
out="$BUILD/cov"; rm -rf "$out"; mkdir -p "$out"
objroot="${SCRATCH:-$out}/cov_obj"; mkdir -p "$objroot"    # Verilator's make cannot build under paths with spaces
fail=0; dats=()
while read -r tb rest; do
  [[ -z "$tb" || "$tb" == \#* ]] && continue
  pattern=$(echo "$rest" | sed -E 's/[[:space:]]+\+.*$//; s/[[:space:]]+$//')
  plus=$(echo "$rest" | grep -oE '\+[A-Za-z_]+=[^ ]+' || true)
  c_info "coverage build + run: $tb"
  # shellcheck disable=SC2086
  if logged "$out/$tb.log" verilator --binary --timing --coverage -Wno-fatal -Wno-lint -Wno-style \
        -I"$RTL_DIR" -DTBTOP="$tb" --top-module "$tb" -Mdir "$objroot/$tb" -o "$tb" \
        "${RTL_FILES[@]}" "verif/tb/$tb.v" &&
     logged -a "$out/$tb.log" "$objroot/$tb/$tb" "+verilator+coverage+file+$out/$tb.dat" $plus &&
     grep -qF "$pattern" "$out/$tb.log"; then
    c_ok "$tb"; dats+=("$out/$tb.dat")
  else
    c_fail "$tb (see $out/$tb.log)"; fail=1
  fi
done < sim/regress.list
[ ${#dats[@]} -gt 0 ] || { c_fail "no coverage data"; exit 1; }

verilator_coverage --write "$out/merged.dat" "${dats[@]}"
verilator_coverage --annotate "$out/annotated" "$out/merged.dat" > "$out/annotate.txt" 2>&1 || true
verilator_coverage --write-info "$out/all.info" "$out/merged.dat"
# keep only the design (rtl/), not the testbenches
python3 - "$out/all.info" "$out/coverage.info" <<'PY'
import sys
recs, cur = [], []
for line in open(sys.argv[1]):
    cur.append(line)
    if line.startswith("end_of_record"):
        recs.append(cur); cur = []
keep = [r for r in recs if any(l.startswith("SF:") and "/rtl/" in "/" + l[3:].strip().lstrip("./") for l in r)]
open(sys.argv[2], "w").writelines(l for r in keep for l in r)
PY
python3 - "$out/coverage.info" > "$out/summary.md" <<'PY'
import sys, os
rows, LF, LH = [], 0, 0
f = None
for line in open(sys.argv[1]):
    if line.startswith("SF:"): f = os.path.basename(line[3:].strip()); lf = lh = 0
    elif line.startswith("DA:"):
        lf += 1; lh += int(line.split(",")[1]) > 0
    elif line.startswith("end_of_record"):
        rows.append((f, lh, lf)); LF += lf; LH += lh
print("### RTL code coverage (Verilator, all regression testbenches)\n")
print("| File | Lines hit | Lines | Coverage |\n|---|---:|---:|---:|")
for f, lh, lf in sorted(rows):
    print(f"| `{f}` | {lh} | {lf} | {100*lh/max(lf,1):.1f}% |")
print(f"| **total** | **{LH}** | **{LF}** | **{100*LH/max(LF,1):.1f}%** |")
PY
cat "$out/summary.md"; summary < "$out/summary.md"
if command -v genhtml >/dev/null 2>&1; then
  genhtml -q "$out/coverage.info" -o "$out/html" && c_ok "HTML report: $out/html/index.html"
else
  c_info "install lcov (sudo apt install lcov) for an HTML report"
fi
tot=$(grep -oE '\*\*[0-9.]+%\*\*' "$out/summary.md" | tr -d '*%')
if [ -n "${MIN_LINE:-}" ] && python3 -c "import sys; sys.exit(not ($tot < $MIN_LINE))"; then
  c_fail "line coverage $tot% < MIN_LINE=$MIN_LINE%"; fail=1
fi
exit $fail
