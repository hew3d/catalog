#!/usr/bin/env bash
# Runs shell steps taken from the workflow files themselves: the list check
# on good and bad lists, the commit to `data` against a local remote, and
# the held-version issues against a stand-in for `gh`. Needs only git and jq.
set -euo pipefail

here="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

fails=0
pass() { echo "ok   $1"; }
fail() { echo "FAIL $1"; fails=$((fails + 1)); }

step() { # <workflow> <step name>: the step's run block
  awk -v name="      - name: $2" '
    $0 == name { step = 1; next }
    step && /^      - name:/ { exit }
    step && /^        run: \|$/ { body = 1; next }
    body { sub(/^          /, ""); print }
  ' "$here/.github/workflows/$1" > "$work/step.sh"
  [ -s "$work/step.sh" ] || { echo "step not found: $2" >&2; exit 2; }
}

# The list check.
step check.yml "Check the lists are sorted and unique"
mv "$work/step.sh" "$work/lists.sh"
if (cd "$here" && bash -e "$work/lists.sh"); then pass "the committed lists pass"
else fail "the committed lists"; fi

lists() { # <pass|fail> <file> <json>
  local dir="$work/lists"
  rm -rf "$dir"; mkdir "$dir"
  printf '%s\n' "$3" > "$dir/$2"
  local got=pass
  (cd "$dir" && bash -e "$work/lists.sh" > /dev/null 2>&1) || got=fail
  if [ "$got" = "$1" ]; then pass "$2 $1: $3"; else fail "$2 should $1: $3"; fi
}
h=0000000000000000000000000000000000000000000000000000000000000000
a() { printf '{"id":"%s","version":"%s","sha256":"%s"}' "$1" "$2" "$h"; }
lists pass accepted.json "[$(a a.b 1.9.0),$(a a.b 1.10.0),$(a a.c 1.0.0)]"
lists fail accepted.json "[$(a a.b 1.10.0),$(a a.b 1.9.0)]"
lists fail accepted.json "[$(a a.c 1.0.0),$(a a.b 1.0.0)]"
lists fail accepted.json "[$(a a.b 1.0.0),$(a a.b 1.0.0)]"
lists fail accepted.json '[{"id":"a.b","version":"1.0.0"}]'
lists fail accepted.json '{}'
lists pass blocked.json '[{"id":"a.b","reason":"r"},{"id":"a.b","version":"1.0.0","reason":"r","link":"https://example.org"}]'
lists fail blocked.json '[{"id":"a.c","reason":"r"},{"id":"a.b","reason":"r"}]'
lists fail blocked.json '[{"id":"a.b","reason":"r"},{"id":"a.b","reason":"s"}]'
lists fail blocked.json '[{"id":"a.b","verison":"1.0.0","reason":"r"}]'
lists fail blocked.json '[{"id":"a.b"}]'
lists fail blocked.json '[{"id":"a.b","reason":"r","link":"http://example.org"}]'
lists fail blocked.json 'not json'
# What the build's validator refuses, the pull request must refuse too.
for id in 'one' 'A.b' 'a..b' 'a.b ' 'a.b\n' 'a.-b' 'hew.tool' 'con.tool' 'lpt1.tool'; do
  lists fail blocked.json "[{\"id\":\"$id\",\"reason\":\"r\"}]"
  lists fail accepted.json "[$(a "$id" 1.0.0)]"
done
for v in 1.2 1.2.3.4 v1.2.0 01.2.0 1.2.0-01 1.2.0- '1.2.0\n' 99999999999999999999.0.0 ''; do
  lists fail blocked.json "[{\"id\":\"a.b\",\"version\":\"$v\",\"reason\":\"r\"}]"
  lists fail accepted.json "[$(a a.b "$v")]"
done
for link in 'https://' 'https:///x' 'https://exa mple.org' 'https://example.org:999999/' \
  'https://example.org\n' ' https://example.org'; do
  lists fail blocked.json "[{\"id\":\"a.b\",\"reason\":\"r\",\"link\":\"$link\"}]"
done
lists fail accepted.json '[{"id":"a.b","version":"1.0.0","sha256":"abc"}]'
lists pass blocked.json '[{"id":"com.example.my-tool","version":"0.1.0-rc.1+build.5","reason":"r","link":"https://sub.example.org:8443/a/b?c=1#d"},{"id":"console.tool","version":"10.20.30","reason":"r"}]'

# hew-cli's own check of the two files, run only by a hew-cli that has it.
# The stand-ins answer as an older release does (a usage error) and as a
# newer one does (the verdict on the folder it is given).
step check.yml "Check accepted.json and blocked.json with hew-cli"
mv "$work/step.sh" "$work/cli.sh"
mkdir -p "$work/old/hew-cli" "$work/new/hew-cli" "$work/broken/hew-cli" "$work/co"
printf '#!/bin/sh\nexit 2\n' > "$work/old/hew-cli/hew-cli"
cat > "$work/new/hew-cli/hew-cli" <<'CLI'
#!/bin/sh
[ "$1 $2 $3" = "catalog check --catalog" ] || exit 2
if [ -e "$4/bad" ]; then echo "blocked.json: a defect"; exit 1; fi
CLI
printf '#!/bin/sh\nexit 101\n' > "$work/broken/hew-cli/hew-cli"
chmod +x "$work"/{old,new,broken}/hew-cli/hew-cli
cli() { # <pass|fail> <old|new|broken> <label>
  local got=pass
  (cd "$work/co" && RUNNER_TEMP="$work/$2" bash -e "$work/cli.sh" > "$work/cli.out" 2>&1) || got=fail
  if [ "$got" = "$1" ]; then pass "$3"; else fail "$3: $(cat "$work/cli.out")"; fi
}
cli pass old "a hew-cli without --catalog skips its list check"
grep -q '^::warning' "$work/cli.out" && pass "the skip is announced" || fail "no warning"
cli pass new "a good checkout passes hew-cli's list check"
touch "$work/co/bad"
cli fail new "a defect hew-cli finds fails the step"
cli fail broken "a hew-cli that crashes fails the step"

# The commit to data.
step build.yml "Commit to data"
mv "$work/step.sh" "$work/commit.sh"
git init -q --bare "$work/remote.git"
git init -q --initial-branch=data "$work/run/data"
git -C "$work/run/data" remote add origin "$work/remote.git"
commit() { # runs the step on $work/runner/out
  (cd "$work/run" && RUNNER_TEMP="$work/runner" bash -e "$work/commit.sh" > "$work/commit.txt" 2>&1)
}
published() { git -C "$work/remote.git" ls-tree -r --name-only data | paste -sd' ' -; }
mkdir -p "$work/runner/out/sources"
for f in catalog plugin-list held sources/one; do echo '[]' > "$work/runner/out/$f.json"; done
if commit && [ "$(published)" = "catalog.json plugin-list.json sources/one.json" ]; then
  pass "commit publishes the list and not held.json"
else fail "commit: $(cat "$work/commit.txt")"; fi
rm "$work/runner/out/plugin-list.json"
echo '{}' > "$work/runner/out/catalog.json"
if ! commit && [ "$(published)" = "catalog.json plugin-list.json sources/one.json" ]; then
  pass "a build with no list does not delete the published one"
else fail "missing list: $(cat "$work/commit.txt")"; fi

# The held-version issues.
step build.yml "Open an issue for each held version"
mv "$work/step.sh" "$work/held.sh"
mkdir -p "$work/bin"
cat > "$work/bin/gh" <<'GH'
#!/usr/bin/env bash
set -eu
case "$1 $2" in
  "issue list") [ -z "${GH_FAIL:-}" ] || exit 1
    jq -R . "$GH_ISSUES" | jq -s 'map({title: .})' ;;
  "issue create") echo "$4" >> "$GH_ISSUES"; cp "$6" "$GH_BODY" ;;
  *) exit 2 ;;
esac
GH
chmod +x "$work/bin/gh"
export GH_ISSUES="$work/issues" GH_BODY="$work/body.md"
held() { PATH="$work/bin:$PATH" RUNNER_TEMP="$work/runner" bash -e "$work/held.sh" > "$work/held.out" 2>&1; }
# 1.0.0-rc.1 has an issue, which must not count for 1.0.0.
echo 'Held: a.b 1.0.0-rc.1' > "$GH_ISSUES"
echo "[{\"id\":\"a.b\",\"version\":\"1.0.0\",\"sha256\":\"$h\",\"heldFor\":[\"startup_added\"]}]" \
  > "$work/runner/out/held.json"
if held && held && [ "$(grep -cx 'Held: a.b 1.0.0' "$GH_ISSUES")" = 1 ] \
  && grep -qF "{\"id\":\"a.b\",\"version\":\"1.0.0\",\"sha256\":\"$h\"}" "$GH_BODY" \
  && grep -qF 'startup_added' "$GH_BODY"; then
  pass "a held version gets one issue with its accepted.json line"
else fail "held issue: $(cat "$work/held.out")"; fi
: > "$GH_ISSUES"
if ! GH_FAIL=1 held && [ ! -s "$GH_ISSUES" ]; then
  pass "a failed issue search opens nothing and fails the step"
else fail "failed search: $(cat "$work/held.out")"; fi
echo '{}' > "$work/runner/out/held.json"
if ! held; then pass "a held.json of another shape fails the step"
else fail "held.json shape"; fi

exit "$fails"
