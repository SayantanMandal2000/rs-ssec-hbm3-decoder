## What and why

## Checklist
- [ ] `make lint-py test-all` passes
- [ ] `make sim` passes (and `make sim-sva` if Vivado is available)
- [ ] RTL change: `make lint sim-verilator equiv formal` pass (or the "Open-source EDA" CI workflow is green)
- [ ] RTL change: `make cocotb` passes; model and generators updated; `make gen results` re-run
- [ ] Numbers in docs regenerated (`make experiments plots`) if affected
- [ ] `CHANGELOG.md` updated
