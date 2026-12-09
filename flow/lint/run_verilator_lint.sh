#!/usr/bin/env bash
# Verilator lint (-Wall) of both top levels in all supported configurations.
#   flow/lint/run_verilator_lint.sh            strict: any warning fails
#   LINT_STRICT=0 flow/lint/run_verilator_lint.sh   report warnings, fail only on errors
source "$(dirname "$0")/../common.sh"
need verilator
out="$BUILD/lint/verilator"; mkdir -p "$out"
fatal=(); [ "${LINT_STRICT:-1}" = 0 ] && fatal=(-Wno-fatal)

configs=(
  "rs_ssec_decoder    -GUSE_CSE=0"
  "rs_ssec_decoder    -GUSE_CSE=1"
  "rs_ssec_decoder_ft -GUSE_CSE=0 -GENABLE_CHECK=0"
  "rs_ssec_decoder_ft -GUSE_CSE=1 -GENABLE_CHECK=1"
  "rs_ssec_decoder_ft -GUSE_CSE=1 -GENABLE_CHECK=1 -GNPOS=19"
)
fail=0; rows=""
for c in "${configs[@]}"; do
  read -r top params <<<"$c"
  tag="${top}_$(echo "$params" | tr -d ' -' | tr '=' '_' )"
  log="$out/$tag.log"
  # shellcheck disable=SC2086
  c_info "verilator --lint-only -Wall --top-module $top $params"
  if logged "$log" verilator --lint-only -Wall "${fatal[@]}" -I"$RTL_DIR" --top-module "$top" $params \
       "$ROOT/flow/lint/verilator.vlt" "${RTL_FILES[@]}"; then
    n=$(grep -c '%Warning' "$log" || true); c_ok "$top $params  ($n warnings)"; rows+="| \`$top\` | \`$params\` | pass | $n |\n"
  else
    c_fail "$top $params  (see $log)"; grep -E '%(Error|Warning)' "$log" | head -20; fail=1; rows+="| \`$top\` | \`$params\` | **fail** | $(grep -c '%' "$log" || true) |\n"
  fi
done
printf "### Verilator lint\n\n| Top | Parameters | Result | Warnings |\n|---|---|---|---:|\n$rows\n" | summary
exit $fail
