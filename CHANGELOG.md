# Changelog

Each version below is published automatically as a GitHub release with a ready-to-install `run-this-repo.zip`.

## [0.2.0] — 2026-12-16

- **Databases:** `--service postgres|mysql|redis|mongo` starts a throwaway, in-memory database
  on a private network with no internet, and passes `DATABASE_URL`, `REDIS_URL`, `MONGODB_URI`,
  `PG*` and `MYSQL_*` to the app. The inspector now detects which databases a project needs
  (dependencies, compose files, `.env.example`, Prisma schemas anywhere in the tree).
- **Docker Hub rate limits:** official images fall back to the `mirror.gcr.io` and
  `public.ecr.aws` mirrors.
- **Fewer false alarms:** "local state" in an ordinary comment no longer looks like Chrome's
  credential store (found on `rq/rq`); browser-credential matches now need browser context.
- Verified on `rq/rq` (Redis) and `gothinkster/node-express-realworld-example-app` (Postgres via Prisma).

**Install:** download `run-this-repo.zip` below. Claude apps: Settings → Capabilities → Skills → upload. Claude Code: unzip into `~/.claude/skills/`.

## [0.1.1] — 2026-12-16

- **Fix:** on Linux as a normal (non-root) user, installs failed because the sandbox
  could not write to its copy of the project. The container now runs as the invoking
  user's uid (still never root). Found by the new CI sandbox test.
- CI now runs ShellCheck and a real Docker sandbox test on every push.
- `SECURITY.md`, `CONTRIBUTING.md`, bilingual issue forms; releases are built automatically.

**Install:** download `run-this-repo.zip` below. Claude apps: Settings → Capabilities → Skills → upload. Claude Code: unzip into `~/.claude/skills/`.

## [0.1.0] — 2026-12-16

First public version.

- **Safe fetch** — shallow clone from github.com only; git hooks, submodules, symlinks, LFS and non-https protocols disabled.
- **Static inspection** — stack detection (Node, Python, Go, Rust, Ruby, Java, static sites, Docker), a suggested run plan, and red flags: install-time hooks, `curl | sh`, credential-folder access, exfiltration webhooks, reverse shells, miners, obfuscation, prebuilt binaries, and text aimed at AI agents. Docs and CI files are reported at lower severity.
- **Docker sandbox** — non-root, all capabilities dropped, read-only root, memory/CPU/PID limits, timeout, no host environment, a copy of the repo only; network on for install and off for run; ports on 127.0.0.1.
- `--ca-bundle` for networks behind a TLS-inspecting proxy.
- Verified end to end on a Flask app and on [httpie/cli](https://github.com/httpie/cli).

**Install:** download `run-this-repo.zip` below. Claude apps: Settings → Capabilities → Skills → upload. Claude Code: unzip into `~/.claude/skills/`.
