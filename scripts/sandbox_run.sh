#!/usr/bin/env bash
# sandbox_run.sh — install and run a cloned repository inside a locked-down Docker container.
#
# Usage:
#   sandbox_run.sh --repo <clone-path> --image <image> --install '<cmd>' --run '<cmd>'
#                  [--port N]... [--run-network] [--timeout SECONDS] [--memory 2g] [--cpus 2]
#                  [--env KEY=VALUE]... [--ca-bundle PATH] [--service NAME]... [--keep]
#   --ca-bundle: extra trusted CA certificates (PEM) for networks behind a TLS-inspecting
#                proxy (corporate networks, cloud sandboxes). Mounted read-only. TLS stays verified.
#   --service:   start a throwaway database next to the app for the run phase:
#                postgres | mysql | redis | mongo. Data lives in memory and is deleted
#                afterwards. Connection details are passed to the app as environment
#                variables (DATABASE_URL, REDIS_URL, MONGODB_URI, PGHOST, ...).
#
# Phases:
#   1. install — network ON (to fetch dependencies), repo copy mounted read-write
#   2. run     — network OFF unless --run-network; ports published on 127.0.0.1 only
# The original clone is never mounted; a fresh copy is.
set -euo pipefail

die() { echo "sandbox: $*" >&2; exit 1; }

repo="" image="" install="true" run="" timeout=300 memory="2g" cpus="2" pids=512
run_network=0 keep=0
ports=() envs=() ca=() services=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    --repo) repo="$2"; shift 2 ;;
    --image) image="$2"; shift 2 ;;
    --install) install="$2"; shift 2 ;;
    --run) run="$2"; shift 2 ;;
    --port) [[ "$2" =~ ^[0-9]{1,5}$ ]] || die "bad port: $2"; ports+=("$2"); shift 2 ;;
    --run-network) run_network=1; shift ;;
    --timeout) [[ "$2" =~ ^[0-9]+$ ]] || die "bad timeout"; timeout="$2"; shift 2 ;;
    --memory) memory="$2"; shift 2 ;;
    --cpus) cpus="$2"; shift 2 ;;
    --env) [[ "$2" =~ ^[A-Za-z_][A-Za-z0-9_]*= ]] || die "bad --env: $2"; envs+=("-e" "$2"); shift 2 ;;
    --ca-bundle) [[ -f "$2" ]] || die "--ca-bundle: no such file: $2"
                 cab="$(cd "$(dirname "$2")" && pwd)/$(basename "$2")"
                 ca=(-v "$cab:/etc/rtr-ca.pem:ro" -e SSL_CERT_FILE=/etc/rtr-ca.pem
                     -e REQUESTS_CA_BUNDLE=/etc/rtr-ca.pem -e PIP_CERT=/etc/rtr-ca.pem
                     -e NODE_EXTRA_CA_CERTS=/etc/rtr-ca.pem -e CURL_CA_BUNDLE=/etc/rtr-ca.pem
                     -e GIT_SSL_CAINFO=/etc/rtr-ca.pem -e CARGO_HTTP_CAINFO=/etc/rtr-ca.pem)
                 shift 2 ;;
    --service) case "$2" in postgres|mysql|redis|mongo) services+=("$2") ;;
                 *) die "unknown --service: $2 (postgres|mysql|redis|mongo)" ;; esac; shift 2 ;;
    --keep) keep=1; shift ;;
    -h|--help) sed -n '2,21p' "$0"; exit 0 ;;
    *) die "unknown option: $1" ;;
  esac
done
[[ -n "$repo" && -d "$repo" ]] || die "--repo must be an existing directory"
[[ -n "$image" ]] || die "--image is required"
[[ "$image" =~ ^[a-z0-9./:_@-]+$ ]] || die "suspicious image name: $image"
[[ -n "$run" ]] || die "--run is required"

command -v docker >/dev/null || die "docker is not installed. Refusing to run on the host."
docker info >/dev/null 2>&1 || die "docker daemon is not reachable. Refusing to run on the host."

ws="$(cd "$repo/.." && pwd)"
work="$ws/sandbox-copy"
rm -rf "$work"
# Copy without .git (keeps hooks/config out) and without following symlinks.
mkdir -p "$work/.rtr-home" "$work/.rtr-bin"
tar -C "$repo" --exclude=.git -cf - . | tar -C "$work" -xf -
chmod -R u+rwX,go+rX "$work"
# The container never runs as root. It runs as the invoking user's uid/gid so it can
# write to the copy; if the invoker is root, it runs as 1000 and the copy is chowned.
if [[ "$(id -u)" == "0" ]]; then
  cuser="1000:1000"; chown -R 1000:1000 "$work"
else
  cuser="$(id -u):$(id -g)"
fi

name="rtr-$(basename "$ws" | tr -c 'a-zA-Z0-9_.-' '-' | cut -c1-40)-$$"
# shellcheck disable=SC2054  # commas belong to --tmpfs options
common=(
  --rm --init
  --user "$cuser"
  --cap-drop ALL
  --security-opt no-new-privileges
  --memory "$memory" --memory-swap "$memory" --cpus "$cpus" --pids-limit "$pids"
  --read-only --tmpfs /tmp:rw,exec,size=1g
  # HOME lives inside the copy so dependencies installed in phase 1 survive into phase 2.
  -e HOME=/work/.rtr-home -e CI=1 -e npm_config_update_notifier=false -e PIP_DISABLE_PIP_VERSION_CHECK=1
  -e PYTHONUSERBASE=/work/.rtr-home/.local -e COREPACK_ENABLE_DOWNLOAD_PROMPT=0
  -e CARGO_HOME=/work/.rtr-home/.cargo -e GOPATH=/work/.rtr-home/go -e GOCACHE=/work/.rtr-home/.cache/go
  -e PATH=/work/.rtr-bin:/work/.rtr-home/.local/bin:/usr/local/cargo/bin:/usr/local/go/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
  -v "$work:/work:rw" -w /work
  --label run-this-repo=1
)
# pip installs into the user base since the image's site-packages is read-only.
pip_user=(-e PIP_USER=1)

# Pull an image; if Docker Hub refuses (rate limit, outage), fall back to the official
# mirrors of Docker Hub's library images (Google's mirror.gcr.io, then AWS public ECR).
# Prints the usable image name.
pull_image() {
  local img="$1"
  if docker pull --quiet "$img" >/dev/null 2>&1 || docker image inspect "$img" >/dev/null 2>&1; then
    echo "$img"; return 0
  fi
  if [[ "$img" != */* ]]; then   # official library image, e.g. python:3.12-slim
    local mirror
    for mirror in "mirror.gcr.io/library/$img" "public.ecr.aws/docker/library/$img"; do
      if docker pull --quiet "$mirror" >/dev/null 2>&1 || docker image inspect "$mirror" >/dev/null 2>&1; then
        echo "$mirror"; return 0
      fi
    done
  fi
  return 1
}

log="$ws/sandbox.log"
: >"$log"
echo "== image: $image" | tee -a "$log"
image="$(pull_image "$image")" || die "cannot pull image (Docker Hub and its public.ecr.aws mirror both failed)"

echo "== phase 1/2: install (network on): $install" | tee -a "$log"
set +e
timeout --kill-after=10 "$timeout" docker run "${common[@]}" "${pip_user[@]}" "${ca[@]}" "${envs[@]}" \
  --name "$name-install" --network bridge \
  "$image" sh -c "$install" 2>&1 | tee -a "$log"
install_rc=${PIPESTATUS[0]}
set -e
echo "== install exit code: $install_rc" | tee -a "$log"
if [[ $install_rc -ne 0 ]]; then
  echo "RESULT=install_failed LOG=$log"; exit 3
fi

# ---- services (databases) for the run phase ----------------------------------------
svcnet="" svc_ids=() svcenv=()
cleanup_services() {
  for c in "${svc_ids[@]}"; do docker rm -f "$c" >/dev/null 2>&1 || true; done
  [[ -n "$svcnet" ]] && docker network rm "$svcnet" >/dev/null 2>&1 || true
}
trap cleanup_services EXIT

start_service() {  # $1 = postgres|mysql|redis|mongo
  local svc="$1" img env=() caps=() ready tmp
  case "$svc" in
    postgres) img=postgres:16-alpine; tmp=/var/lib/postgresql/data
              env=(-e POSTGRES_USER=app -e POSTGRES_PASSWORD=app -e POSTGRES_DB=app)
              caps=(--cap-add CHOWN --cap-add SETUID --cap-add SETGID --cap-add DAC_OVERRIDE --cap-add FOWNER)
              ready="pg_isready -U app -d app"
              svcenv+=(-e DATABASE_URL=postgres://app:app@postgres:5432/app -e PGHOST=postgres -e PGPORT=5432
                       -e PGUSER=app -e PGPASSWORD=app -e PGDATABASE=app
                       -e POSTGRES_HOST=postgres -e POSTGRES_USER=app -e POSTGRES_PASSWORD=app -e POSTGRES_DB=app) ;;
    mysql)    img=mysql:8.4; tmp=/var/lib/mysql
              env=(-e MYSQL_ROOT_PASSWORD=root -e MYSQL_USER=app -e MYSQL_PASSWORD=app -e MYSQL_DATABASE=app)
              caps=(--cap-add CHOWN --cap-add SETUID --cap-add SETGID --cap-add DAC_OVERRIDE --cap-add FOWNER)
              ready="mysqladmin ping -h 127.0.0.1 -uapp -papp --silent"
              svcenv+=(-e MYSQL_HOST=mysql -e MYSQL_PORT=3306 -e MYSQL_USER=app -e MYSQL_PASSWORD=app -e MYSQL_DATABASE=app)
              [[ " ${services[*]} " == *" postgres "* ]] || svcenv+=(-e DATABASE_URL=mysql://app:app@mysql:3306/app) ;;
    redis)    img=redis:7-alpine; tmp=/data
              caps=(--cap-add CHOWN --cap-add SETUID --cap-add SETGID --cap-add DAC_OVERRIDE --cap-add FOWNER)
              ready="redis-cli ping"
              svcenv+=(-e REDIS_URL=redis://redis:6379/0 -e REDIS_HOST=redis -e REDIS_PORT=6379) ;;
    mongo)    img=mongo:7; tmp=/data/db
              caps=(--cap-add CHOWN --cap-add SETUID --cap-add SETGID --cap-add DAC_OVERRIDE --cap-add FOWNER)
              ready="mongosh --quiet --eval db.runCommand({ping:1}).ok"
              svcenv+=(-e MONGODB_URI=mongodb://mongo:27017/app -e MONGO_URL=mongodb://mongo:27017/app) ;;
  esac
  echo "== service: $svc ($img), in-memory, reachable from the app as host '$svc'" | tee -a "$log"
  img="$(pull_image "$img")" || die "cannot pull the $svc image"
  # Official images, not repository code: they get the few capabilities their entrypoints
  # need to drop to their own user, and nothing else. Data on tmpfs, no published ports.
  local id
  # No --rm, so a failed service's log can still be read; cleanup_services removes it.
  id="$(docker run -d --name "$name-svc-$svc" --network "$svcnet" --network-alias "$svc" \
        --cap-drop ALL "${caps[@]}" --security-opt no-new-privileges \
        --memory 1g --pids-limit 512 --tmpfs "$tmp:rw,size=1g" --label run-this-repo=1 \
        "${env[@]}" "$img")"
  svc_ids+=("$id")
  for _ in $(seq 1 90); do
    docker exec "$id" sh -c "$ready" >/dev/null 2>&1 && { echo "== service $svc ready" | tee -a "$log"; return 0; }
    [[ "$(docker inspect -f '{{.State.Running}}' "$id" 2>/dev/null)" == true ]] || break
    sleep 1
  done
  docker logs --tail 20 "$id" 2>&1 | tee -a "$log"
  die "service $svc did not become ready"
}

if [[ ${#services[@]} -gt 0 ]]; then
  # --internal: the network has no route out, so services and the app can talk to each
  # other but not to the internet (unless the app also gets --run-network).
  svcnet="$name-net"
  docker network create --internal --label run-this-repo=1 "$svcnet" >/dev/null
  for s in "${services[@]}"; do start_service "$s"; done
fi

net=(--network none)
[[ -n "$svcnet" ]] && net=(--network "$svcnet")
[[ $run_network -eq 1 ]] && net=(--network bridge)
pub=()
for p in "${ports[@]}"; do pub+=(-p "127.0.0.1:$p:$p"); done
if [[ ${#ports[@]} -gt 0 && $run_network -eq 0 ]]; then
  # Docker cannot publish ports from a network without outbound access, so serving
  # a port means the container also gets outbound network. Make that a conscious choice.
  die "--port needs --run-network (Docker cannot publish ports from an isolated network). Confirm with the user, then pass --run-network."
fi

echo "== phase 2/2: run (network $([[ $run_network -eq 1 ]] && echo on || echo off)): $run" | tee -a "$log"
[[ ${#ports[@]} -gt 0 ]] && echo "== ports: ${ports[*]} -> http://127.0.0.1:<port>" | tee -a "$log"
set +e
docker create "${common[@]}" "${pip_user[@]}" "${ca[@]}" "${svcenv[@]}" "${envs[@]}" "${net[@]}" "${pub[@]}" \
  --name "$name-run" "$image" sh -c "$run" >/dev/null
# With --run-network the app sits on the default bridge (for ports / internet) and is
# also attached to the services network.
if [[ -n "$svcnet" && $run_network -eq 1 ]]; then docker network connect "$svcnet" "$name-run"; fi
timeout --kill-after=10 "$timeout" docker start -a "$name-run" 2>&1 | tee -a "$log"
run_rc=${PIPESTATUS[0]}
set -e
docker rm -f "$name-run" >/dev/null 2>&1 || true
[[ $keep -eq 1 ]] || rm -rf "$work"
if [[ $run_rc -eq 124 ]]; then
  echo "RESULT=timeout_reached LOG=$log   (normal for servers: it ran until the time limit)"
elif [[ $run_rc -eq 0 ]]; then
  echo "RESULT=ok LOG=$log"
else
  echo "RESULT=run_failed EXIT=$run_rc LOG=$log"; exit 4
fi
