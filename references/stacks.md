# Per-stack notes

The inspector's `plan` is a first guess. Check it against the README.

General rule for servers: they must listen on `0.0.0.0` inside the container, or
the published port on `127.0.0.1` will not reach them.

## Node (`package.json`)
- Image: `node:22-bookworm-slim` (check `engines.node` / `.nvmrc` for the version).
- Install: `npm ci` with a lockfile, else `npm install`. pnpm/yarn via `corepack pnpm …` / `corepack yarn …`
  (not `corepack enable`: the container root filesystem is read-only).
- To skip lifecycle scripts flagged as risky: `npm ci --ignore-scripts` (may break native modules — tell the user).
- Vite: `npm run dev -- --host 0.0.0.0` (port 5173). Next: `npx next dev -H 0.0.0.0` (3000).
- CLI packages: run the `bin` with `npx --no-install <bin> --help` as a smoke test.

## Python (`pyproject.toml`, `requirements.txt`, `setup.py`)
- Image: `python:3.12-slim` (check `requires-python`).
- Packages install to `$HOME/.local` (inside the copy) because `PIP_USER=1` is set.
- Flask `flask --app app run --host 0.0.0.0` (5000); FastAPI `uvicorn main:app --host 0.0.0.0` (8000);
  Streamlit `streamlit run app.py --server.address 0.0.0.0` (8501); Gradio `GRADIO_SERVER_NAME=0.0.0.0` (7860).
- Libraries with no entry point: run the test suite (`pip install pytest && pytest -q`) or a one-line import.
- ML projects (torch etc.): large downloads, often need a GPU — warn before installing.

## CLIs in general
- The sandbox has no terminal and no stdin. Some CLIs then think input is piped in
  (HTTPie: pass `--ignore-stdin`). Prefer `--help`, `--version` and an offline example
  as the smoke test, e.g. `http --ignore-stdin --offline POST example.org a=1`.

## Go (`go.mod`)
- Image: `golang:1.23` (match the `go` line in go.mod). Build to `/work/.rtr-bin/app`, which is on PATH.

## Rust (`Cargo.toml`)
- Image: `rust:1-slim`. `cargo build --release`, then run `target/release/<name>`.

## Static sites (`index.html` only)
- `python -m http.server 8000 --bind 0.0.0.0` in `python:3.12-slim`.

## Has its own Dockerfile / compose
- Building a Dockerfile runs its `RUN` steps on the Docker daemon. Read it first.
  Reject compose files that use `privileged`, `network_mode: host`, host paths, or the Docker socket.
- Prefer the generic plan above unless the project only works through its Dockerfile.

## Needs a database
`--service postgres|mysql|redis|mongo` (repeatable) starts a throwaway, in-memory database on
a private network with no internet. The app sees:

| Service | Host | Variables passed to the app |
|---|---|---|
| postgres | `postgres:5432` | `DATABASE_URL=postgres://app:app@postgres:5432/app`, `PGHOST` `PGUSER` `PGPASSWORD` `PGDATABASE`, `POSTGRES_*` |
| mysql | `mysql:3306` | `DATABASE_URL=mysql://app:app@mysql:3306/app` (if no postgres), `MYSQL_*` |
| redis | `redis:6379` | `REDIS_URL=redis://redis:6379/0`, `REDIS_HOST`, `REDIS_PORT` |
| mongo | `mongo:27017` | `MONGODB_URI` / `MONGO_URL=mongodb://mongo:27017/app` |

- Other variable names: add `--env NAME=value`, e.g. `--env DB_HOST=postgres`.
- Prisma: `npx prisma migrate deploy` (or `db push`) at the start of `--run`. Django: `python manage.py migrate && …`.
- Rails: `bin/rails db:prepare && …`.

## Needs secrets
- `.env.example` → ask the user which values matter; use dummies where possible; never ask for real keys in chat.
