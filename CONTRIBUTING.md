# Contributing

Maintainers: **Riya Das** and **Sayantan Mandal**. Both commit and push through
pull requests; nobody pushes to `main` directly. See [Working together](#working-together).

## Ground rules

1. **The model is the golden reference.** Any change to RTL behaviour needs the
   matching change in `model/rs_ssec/` and in the generators under `scripts/`, plus a
   test. Behaviour changes without a model change are rejected.
2. **Never edit generated files by hand**: `rtl/gf16_cmul_bank_cse_p*.v`,
   `verif/tb/tb_rs_ssec_decoder_ft.v`, `verif/tb/tb_rs_ssec_decoder_29_27.v`, `results/*`,
   `experiments/results/*`. Regenerate them with `make gen results experiments plots`.
3. **Numbers in docs come from scripts.** If you quote a figure, it must be produced
   by `scripts/`, `experiments/` or a test.

## Workflow

```bash
make install && pre-commit install
git switch -c feature/<topic>
# ... change ...
make lint-py test-all sim          # required
make cocotb                        # required for RTL changes
make lint sim-verilator equiv formal   # required for RTL changes (open-source flow, also in CI)
make sim-sva                       # if Vivado is available
```

Use [Conventional Commits](https://www.conventionalcommits.org/) (`feat(rtl): …`, `fix(model): …`, `docs: …`).
Bump the version in `pyproject.toml` and `CHANGELOG.md`, and tag `vX.Y.Z` to release.

## Style

* Verilog-2005 for synthesizable RTL; SystemVerilog only under `verif/`.
* 4-space indent, `snake_case`, one module per file, parameters in UPPER_CASE.
* Asynchronous active-low reset `rst_n`; every register reset.
* Python: ruff (lint + format), type hints for public functions.

## Working together

### One-time setup

**1. Sayantan creates the GitHub repo and pushes** (the repo lives under his account;
the author emails are already set on the history):

```bash
cd rs-ssec-hbm3-decoder
git config user.name  "Sayantan Mandal"
git config user.email "sayantanmandalpiku@gmail.com"
gh repo create rs-ssec-hbm3-decoder --public --source . --push
git push origin --tags
gh api -X PUT repos/<sayantan-github-username>/rs-ssec-hbm3-decoder/collaborators/<riya-github-username> -f permission=maintain
```

Without `gh`: create an empty repo on github.com (no README, licence or .gitignore), then
`git remote add origin https://github.com/<sayantan-github-username>/rs-ssec-hbm3-decoder.git && git push -u origin main --tags`,
and add Riya under Settings → Collaborators.

**2. Riya accepts the invitation** (e-mail or github.com/notifications), then:

```bash
git clone https://github.com/<sayantan-github-username>/rs-ssec-hbm3-decoder.git && cd rs-ssec-hbm3-decoder
git config user.name  "Riya Das"
git config user.email "riyadasmailbox6@gmail.com"
make install && pre-commit install
```

Each person sets their **own** identity in their clone. The repo stores none, so
commits are never misattributed. Check before the first commit:
`git config user.name && git config user.email`.

**3. Protect `main`** (either maintainer, once CI has run at least once):

```bash
gh api -X PUT repos/<sayantan-github-username>/rs-ssec-hbm3-decoder/branches/main/protection --input - <<'JSON'
{
  "required_status_checks": {"strict": true, "contexts": [
    "Model, theorems, generated files (3.10)", "Model, theorems, generated files (3.12)",
    "Ruff", "RTL regression (Icarus Verilog)", "Experiments (smoke)"]},
  "enforce_admins": true,
  "required_pull_request_reviews": {"required_approving_review_count": 1,
                                    "require_code_owner_reviews": true, "dismiss_stale_reviews": true},
  "required_linear_history": true,
  "required_conversation_resolution": true,
  "allow_force_pushes": false,
  "allow_deletions": false,
  "restrictions": null
}
JSON
```

The result: every change to `main` is a pull request, approved by the *other*
maintainer (see `.github/CODEOWNERS`), with green CI and a linear history.
Branch protection is free on public repos; private repos need GitHub Pro or Team.

### Daily flow

```bash
git switch main && git pull --rebase            # start from the latest main
git switch -c rd/<topic>                        # Riya: rd/…   Sayantan: sm/…
# … edit, then:
make lint-py test sim                           # before every push
git commit -m "feat(rtl): parity bit on L_r"    # Conventional Commits
git push -u origin HEAD
gh pr create --fill                             # the other maintainer reviews
```

* Merge with **Squash and merge** once CI is green and the other maintainer has approved. The branch is then deleted.
* If `main` moved while you worked: `git fetch && git rebase origin/main && git push --force-with-lease`
  (only on your own branch, never on `main`).
* Keep PRs small and single-purpose. Open a draft PR early to signal what you are working on.

### Working on the same change

When you pair on a commit, credit both authors with a trailer on its last lines:

```
feat(verif): SVA for latency under back-to-back requests

Co-authored-by: Riya Das <riya-email>
Co-authored-by: Sayantan Mandal <sayantan-email>
```

GitHub shows both avatars on the commit, and both of you are counted as contributors.

### Avoiding conflicts

* **Generated files** (`rtl/gf16_cmul_bank_cse_p*.v`, the generated testbenches, `results/`,
  `experiments/results/`, `docs/figures/experiments/`): never resolve conflicts by hand.
  Take either side, run `make gen results experiments plots`, and commit the output.
* Agree in the PR or an issue who owns a large refactor (for example renaming RTL ports)
  before starting it.
* Releases: either maintainer bumps `pyproject.toml` and `CHANGELOG.md` in a PR, then after
  the merge runs `git tag -a vX.Y.Z -m "…" && git push origin vX.Y.Z`. The release workflow does the rest.
