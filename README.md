# run-this-repo — شغّلها لي

[![test](https://github.com/9kkd/run-this-repo/actions/workflows/test.yml/badge.svg)](https://github.com/9kkd/run-this-repo/actions/workflows/test.yml)
[![release](https://img.shields.io/github/v/release/9kkd/run-this-repo)](https://github.com/9kkd/run-this-repo/releases/latest)
[![license: MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

**A Claude skill that runs any GitHub project for you — safely.**
Give Claude a GitHub link, and it clones the repository without executing anything,
checks it for red flags, tells you what it found and how it plans to run it, and then
— only with your OK — installs and runs it inside a locked-down Docker sandbox.

[العربية](README.ar.md)

```
You:    run this for me: https://github.com/some/project
Claude: It's a Flask web app. Plan: python:3.12-slim, pip install -r requirements.txt,
        python app.py on port 5000. No red flags found. Run it?
You:    yes
Claude: Running at http://127.0.0.1:5000 — here's what it printed…
```

## Why

People find interesting projects on GitHub every day and want to try them, but
`git clone && npm install` runs strangers' code with access to your files, SSH keys
and cloud credentials. Install-time malware (npm `postinstall`, `setup.py`) is a real,
recurring problem. This skill makes "just try it" safe by default.

## How it works

1. **Fetch** — shallow clone, git hooks disabled, no submodules, no symlinks, https only.
2. **Inspect** — static scan, nothing executed: stack detection, run plan, and red flags
   (install hooks, `curl | sh`, credential access, webhooks, obfuscation, binaries,
   prompt injection aimed at AI agents…).
3. **Report & confirm** — you see the plan and the risks before anything runs.
4. **Sandbox run** — Docker container: non-root, all capabilities dropped, read-only root,
   memory/CPU/PID limits, timeout, no host env or secrets, a *copy* of the repo only.
   Network on for install, **off** for run (unless you agree otherwise).
5. **Result** — what happened, what it printed, the local URL, and cleanup.

Full threat model and limits: [`references/safety-model.md`](references/safety-model.md).

## Install

Requires **Docker** (running) and **git**, **bash**, **python3** on the machine Claude runs on.

**Claude Code** — personal skill:
```bash
git clone https://github.com/9kkd/run-this-repo ~/.claude/skills/run-this-repo
```
or per project: clone into `.claude/skills/run-this-repo` inside your project.

**Claude apps (claude.ai / desktop)** — download `run-this-repo.zip` from the
[latest release](https://github.com/9kkd/run-this-repo/releases/latest) and upload it under
Settings → Capabilities → Skills.

Then just ask: *"run https://github.com/owner/repo"* or *"شغّل لي هذا المشروع"*.

## Use the scripts directly

```bash
bash scripts/fetch.sh owner/repo                      # prints CLONE=<path>
python3 -I scripts/inspect_repo.py <path>             # JSON report
bash scripts/sandbox_run.sh --repo <path> --image python:3.12-slim \
     --install 'pip install -r requirements.txt' --run 'python app.py' \
     --port 5000 --run-network --timeout 120
bash scripts/cleanup.sh <workspace>
```

Projects that need a database: add `--service postgres` (or `mysql`, `redis`, `mongo`) — a
throwaway, in-memory database on a private network, wired in through `DATABASE_URL` and friends.

Behind a TLS-inspecting proxy (company network, cloud sandbox), add
`--ca-bundle /path/to/ca.pem` so installs can verify certificates.

## Layout

```
SKILL.md                  instructions Claude follows
scripts/fetch.sh          safe clone
scripts/inspect_repo.py   static inspection (stdlib only)
scripts/sandbox_run.sh    Docker sandbox runner
scripts/cleanup.sh        remove workspaces and leftover containers
references/               safety model, per-stack notes
tests/                    fixture-based tests:  bash tests/test_inspect.sh
```

## Limits (read these)

A container is not a VM; the install phase has network access; static scanning is
heuristic — "no red flags" is not a guarantee. For code you believe is hostile, use
a throwaway VM. Details in the safety model.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Found a way around the sandbox? Please report it
privately — see [SECURITY.md](SECURITY.md).

New red-flag patterns, stack recipes, and test fixtures are very welcome. Every new
pattern should come with a fixture in `tests/fixtures/` and a check in
`tests/test_inspect.sh`. Fixtures must be inert (strings only, never working payloads).

## License

MIT
