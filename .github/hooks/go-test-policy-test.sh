#!/usr/bin/env bash
# Exercise the hook without a database or a Go toolchain.
set -euo pipefail
cd "$(dirname "$0")"
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
printf '%s\n' '#!/usr/bin/env bash' 'echo "$*"' > "$scratch/go"
chmod +x "$scratch/go"
run() { env -i PATH="$scratch:/usr/bin:/bin" "$@" ./go-test.sh; }
refuse() {
  if run "$@"; then
    echo "expected missing database settings to stop the hook" >&2
    exit 1
  fi
}
tests='test -race -timeout 120s ./...'
[[ $(run) == "$tests" ]] || { echo "unexpected go commands" >&2; exit 1; }
[[ $(run CI=true KUPEY_OFFLINE_GATE=1) == "$tests" ]] || { echo "unexpected go commands" >&2; exit 1; }
refuse CI=true
refuse CI=true GITHUB_ACTIONS=true KUPEY_OFFLINE_GATE=1
refuse CI=true KUPEY_OFFLINE_GATE=1 TEST_DATABASE_URL=test
refuse CI=true KUPEY_OFFLINE_GATE=1 MIGRATE_DATABASE_URL=migrate
migrate='run ./cmd/hello-kupe migrate'
[[ $(run CI=true GITHUB_ACTIONS=true MIGRATE_DATABASE_URL=migrate TEST_DATABASE_URL=test) == "$migrate"$'\n'"$migrate"$'\n'"$tests" ]] || { echo "unexpected go commands" >&2; exit 1; }
