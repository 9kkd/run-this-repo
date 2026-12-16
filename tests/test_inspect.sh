#!/usr/bin/env bash
# shellcheck disable=SC2034  # variables are read inside eval'd checks
# Static-inspection tests. Runs nothing from the fixtures.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
insp="$here/../scripts/inspect_repo.py"
fail=0
check() { if eval "$2"; then echo "ok   - $1"; else echo "FAIL - $1"; fail=1; fi; }

evil="$(python3 -I "$insp" "$here/fixtures/evil")"
clean="$(python3 -I "$insp" "$here/fixtures/clean")"
j() { python3 -I -c "import json,sys; d=json.load(sys.stdin); print(eval(sys.argv[1]))" "$2" <<<"$1"; }

check "evil: risk level high"            '[[ $(j "$evil" "d[\"risk_level\"]") == high ]]'
check "evil: flags postinstall hook"     '[[ $(j "$evil" "any(\"postinstall\" in r[\"why\"] for r in d[\"risks\"])") == True ]]'
check "evil: flags curl | sh"            '[[ $(j "$evil" "any(\"pipes it\" in r[\"why\"] for r in d[\"risks\"])") == True ]]'
check "evil: flags ~/.ssh access"        '[[ $(j "$evil" "any(\"credential folders\" in r[\"why\"] for r in d[\"risks\"])") == True ]]'
check "evil: flags discord webhook"      '[[ $(j "$evil" "any(\"Discord\" in r[\"why\"] for r in d[\"risks\"])") == True ]]'
check "evil: flags prompt injection"     '[[ $(j "$evil" "any(\"AI agent\" in r[\"why\"] for r in d[\"risks\"])") == True ]]'
check "evil: flags Chrome Login Data"    '[[ $(j "$evil" "any(\"browser credential\" in r[\"why\"] for r in d[\"risks\"])") == True ]]'
check "evil: flags eval(atob)"           '[[ $(j "$evil" "any(\"obfuscation\" in r[\"why\"] for r in d[\"risks\"])") == True ]]'
check "clean: risk level low"            '[[ $(j "$clean" "d[\"risk_level\"]") == low ]]'
check "clean: detects python"            '[[ $(j "$clean" "\"python\" in d[\"stack\"]") == True ]]'
check "clean: plans python app.py"       '[[ $(j "$clean" "d[\"plan\"][\"run\"]") == "python app.py" ]]'
check "clean: flask port 5000"           '[[ $(j "$clean" "d[\"plan\"][\"ports\"]") == "[5000]" ]]'

docs="$(python3 -I "$insp" "$here/fixtures/docs-only")"
check "docs: curl|sh in docs is only low" '[[ $(j "$docs" "d[\"risk_level\"]") == low ]]'
check "docs: still reported"              '[[ $(j "$docs" "len(d[\"risks\"]) > 0") == True ]]'

db="$(python3 -I "$insp" "$here/fixtures/with-db")"
check "db: detects postgres + redis"      '[[ $(j "$db" "\",\".join(d[\"plan\"][\"services\"])") == postgres,redis ]]'
check "db: risk level low"                '[[ $(j "$db" "d[\"risk_level\"]") == low ]]'
check "clean: needs no services"          '[[ $(j "$clean" "d[\"plan\"][\"services\"]") == "[]" ]]'

# fetch.sh input validation (no network needed for rejections)
f="$here/../scripts/fetch.sh"
check "fetch rejects non-github host"    '! bash "$f" https://gitlab.com/a/b >/dev/null 2>&1'
check "fetch rejects option-like ref"    '! bash "$f" a/b --upload-pack=x >/dev/null 2>&1'
check "fetch rejects junk"               '! bash "$f" "a/b;rm -rf ~" >/dev/null 2>&1'
exit $fail
