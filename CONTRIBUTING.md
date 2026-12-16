# Contributing · المساهمة

Contributions in English or Arabic are welcome. · نرحب بالمساهمات بالعربي أو الإنجليزي.

## Good first contributions
- **A new red flag** — add a pattern in `scripts/inspect_repo.py`, an *inert* fixture in
  `tests/fixtures/`, and a check in `tests/test_inspect.sh`. Fixtures are strings only:
  never commit a working payload.
- **A stack recipe** — notes in `references/stacks.md`, and detection in `detect()` if needed.
- **A repo that didn't run** — open an issue with the "Repo didn't run" form.

## Before opening a pull request
```bash
bash tests/test_inspect.sh
shellcheck -S warning scripts/*.sh tests/*.sh
```
Never weaken a sandbox default (see `references/safety-model.md`) without discussing it in an issue first.

## Releasing
Add a new `## [X.Y.Z]` section at the top of `CHANGELOG.md` and push to main. Once the full test workflow passes, GitHub Actions builds
`run-this-repo.zip`, tags `vX.Y.Z` and publishes the release.
