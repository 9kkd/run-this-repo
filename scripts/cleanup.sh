#!/usr/bin/env bash
# cleanup.sh — remove a workspace created by fetch.sh and any leftover sandbox containers.
# Usage: cleanup.sh <workspace-path> | --all
set -euo pipefail
home="${RUN_THIS_REPO_HOME:-$HOME/.cache/run-this-repo}"
home="$(cd "$home" 2>/dev/null && pwd || echo "$home")"

if command -v docker >/dev/null && docker info >/dev/null 2>&1; then
  ids="$(docker ps -aq --filter label=run-this-repo=1)"
  [[ -n "$ids" ]] && docker rm -f $ids >/dev/null
fi

target="${1:?usage: cleanup.sh <workspace-path> | --all}"
if [[ "$target" == "--all" ]]; then
  rm -rf "${home:?}"/*
  echo "removed all workspaces under $home"; exit 0
fi
abs="$(cd "$target" && pwd)"
# Refuse to delete anything outside the run-this-repo home.
[[ "$abs" == "$home"/* ]] || { echo "cleanup: refusing to delete outside $home: $abs" >&2; exit 1; }
rm -rf "$abs"
echo "removed $abs"
