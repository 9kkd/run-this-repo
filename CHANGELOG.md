# Changelog

Each version below is published automatically as a GitHub release with a ready-to-install `run-this-repo.zip`.

## [0.1.0] — 2026-12-16

First public version.

- **Safe fetch** — shallow clone from github.com only; git hooks, submodules, symlinks, LFS and non-https protocols disabled.
- **Static inspection** — stack detection (Node, Python, Go, Rust, Ruby, Java, static sites, Docker), a suggested run plan, and red flags: install-time hooks, `curl | sh`, credential-folder access, exfiltration webhooks, reverse shells, miners, obfuscation, prebuilt binaries, and text aimed at AI agents. Docs and CI files are reported at lower severity.
- **Docker sandbox** — non-root, all capabilities dropped, read-only root, memory/CPU/PID limits, timeout, no host environment, a copy of the repo only; network on for install and off for run; ports on 127.0.0.1.
- `--ca-bundle` for networks behind a TLS-inspecting proxy.
- Verified end to end on a Flask app and on [httpie/cli](https://github.com/httpie/cli).

**Install:** download `run-this-repo.zip` below. Claude apps: Settings → Capabilities → Skills → upload. Claude Code: unzip into `~/.claude/skills/`.
