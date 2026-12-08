#!/usr/bin/env bash
# EXPERIMENTAL: RTL-to-GDSII of rs_ssec_decoder_ft on sky130 with OpenLane 2.
# Needs Docker (or Nix) and ~10 GB for the PDK and image. Not part of CI.
#   pip install openlane
#   flow/openlane/run_openlane.sh            -> flow/openlane/runs/<tag>/ (final/gds, reports, metrics.json)
# The design has ~900 I/O pins (304-bit input, 304/272-bit outputs), so the die is
# pin-limited; in an SoC it would be placed without pads next to the memory PHY.
source "$(dirname "$0")/../common.sh"
need openlane
cd "$ROOT/flow/openlane"
openlane --dockerized config.json "$@"
