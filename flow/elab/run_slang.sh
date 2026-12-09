#!/usr/bin/env bash
# Strict SystemVerilog elaboration of both top levels in every supported configuration
# with slang (the yosys-slang plugin bundled with the OSS CAD Suite). slang is the most
# complete open-source SV front end: it plays the role of the elaboration step of a
# commercial simulator (VCS `vcs`, Xcelium `xmelab`), and is stricter than Verilator.
#   flow/elab/run_slang.sh                  all configurations
# Logs: build/elab/<top>_<params>.log
source "$(dirname "$0")/../common.sh"
need yosys
yosys -q -m slang -p "help read_slang" > /dev/null 2>&1 ||
  { c_fail "yosys-slang plugin not found (needs a recent OSS CAD Suite: share/yosys/plugins/slang.so)"; exit 127; }
out="$BUILD/elab"; mkdir -p "$out"
configs=(
  "rs_ssec_decoder    USE_CSE=0"
  "rs_ssec_decoder    USE_CSE=1"
  "rs_ssec_decoder_ft USE_CSE=0 ENABLE_CHECK=0"
  "rs_ssec_decoder_ft USE_CSE=1 ENABLE_CHECK=1"
  "rs_ssec_decoder_ft USE_CSE=1 ENABLE_CHECK=1 NPOS=19"
)
fail=0; rows=""
for c in "${configs[@]}"; do
  read -r top params <<<"$c"
  G=""; for p in $params; do G+=" -G $p"; done
  tag="${top}_$(echo "$params" | tr ' =' '__')"
  c_info "slang: $top $params"
  if logged "$out/$tag.log" yosys -m slang -p "read_slang -I $RTL_DIR --top $top$G ${RTL_FILES[*]}; hierarchy -check -top $top; stat"; then
    c_ok "$top $params"; rows+="| \`$top\` | \`$params\` | pass |\n"
  else
    c_fail "$top $params (see $out/$tag.log)"; grep -E "error|ERROR" "$out/$tag.log" | head -10; fail=1
    rows+="| \`$top\` | \`$params\` | **fail** |\n"
  fi
done
printf "### Elaboration (slang)\n\n| Top | Parameters | Result |\n|---|---|---|\n$rows\n" | summary
exit $fail
