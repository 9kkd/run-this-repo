#!/usr/bin/env bash
# fetch.sh — clone a GitHub repository WITHOUT executing anything from it.
# Usage: fetch.sh <https://github.com/owner/repo | owner/repo> [ref]
# Prints: WORKSPACE=<dir>  CLONE=<dir>/repo  COMMIT=<sha>
set -euo pipefail

die() { echo "fetch: $*" >&2; exit 1; }

[[ $# -ge 1 ]] || die "usage: fetch.sh <github-url|owner/repo> [ref]"
input="$1"; ref="${2:-}"

# Normalise input to owner/repo, accepting only github.com.
spec="$input"
spec="${spec%/}"; spec="${spec%.git}"
case "$spec" in
  https://github.com/*) spec="${spec#https://github.com/}" ;;
  http://github.com/*)  spec="${spec#http://github.com/}" ;;
  github.com/*)         spec="${spec#github.com/}" ;;
  git@github.com:*)     spec="${spec#git@github.com:}" ;;
  *://*|*@*)            die "only github.com repositories are supported: $input" ;;
esac
# Drop /tree/<ref>/... or /blob/... suffixes, taking the ref if none was given.
if [[ "$spec" =~ ^([^/]+/[^/]+)/(tree|blob)/([^/]+) ]]; then
  [[ -z "$ref" ]] && ref="${BASH_REMATCH[3]}"
  spec="${BASH_REMATCH[1]}"
fi
spec="$(cut -d/ -f1-2 <<<"$spec")"
[[ "$spec" =~ ^[A-Za-z0-9-]{1,39}/[A-Za-z0-9._-]{1,100}$ ]] || die "not a valid owner/repo: $input"
[[ -z "$ref" || "$ref" =~ ^[A-Za-z0-9._/-]{1,200}$ ]] || die "invalid ref: $ref"
[[ "$ref" != -* ]] || die "invalid ref: $ref"

home="${RUN_THIS_REPO_HOME:-$HOME/.cache/run-this-repo}"
mkdir -p "$home"
ws="$(mktemp -d "$home/${spec//\//__}.XXXXXX")"
clone="$ws/repo"

# Defensive git: no hooks, no submodules, no LFS smudge, no credential prompts,
# no protocol other than https, ignore the user's global/system git config.
export GIT_TERMINAL_PROMPT=0 GIT_LFS_SKIP_SMUDGE=1 GIT_CONFIG_NOSYSTEM=1
export GIT_CONFIG_GLOBAL=/dev/null GIT_ALLOW_PROTOCOL=https
gitsafe=(git -c core.hooksPath=/dev/null -c core.symlinks=false
         -c protocol.file.allow=never -c submodule.recurse=false
         -c core.fsmonitor=false -c credential.helper=)

url="https://github.com/$spec.git"
if [[ -n "$ref" ]]; then
  "${gitsafe[@]}" clone --quiet --depth 1 --no-recurse-submodules --branch "$ref" -- "$url" "$clone" 2>/dev/null \
  || { # ref may be a commit SHA rather than a branch/tag
       "${gitsafe[@]}" init --quiet "$clone"
       "${gitsafe[@]}" -C "$clone" fetch --quiet --depth 1 -- "$url" "$ref"
       "${gitsafe[@]}" -C "$clone" checkout --quiet FETCH_HEAD; }
else
  "${gitsafe[@]}" clone --quiet --depth 1 --no-recurse-submodules -- "$url" "$clone"
fi

commit="$("${gitsafe[@]}" -C "$clone" rev-parse HEAD)"
echo "WORKSPACE=$ws"
echo "CLONE=$clone"
echo "REPO=$spec"
echo "COMMIT=$commit"
