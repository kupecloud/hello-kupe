#!/usr/bin/env bash
# Render both charts: require the expected hostname or the specific chart error.
set -euo pipefail

render() {
  # The `+` form keeps an empty list working on the bash 3.2 that macOS ships.
  helm template x "$chart" --set tenant=acme,cluster=c1 ${images[@]+"${images[@]}"} "$@"
}

expect_hostname() {
  local hostname="$1" output count
  shift
  output="$(render "$@")"
  count="$(grep -Fc -- "- \"$hostname\"" <<< "$output" || true)"
  if [[ "$count" != "$route_count" ]]; then
    echo "FAIL: $chart expected $route_count routes with hostname $hostname" >&2
    echo "$output" >&2
    exit 1
  fi
}

expect_failure() {
  local message="$1" output
  shift
  if output="$(render "$@" 2>&1)"; then
    echo "FAIL: $chart unexpectedly rendered: $*" >&2
    exit 1
  fi
  if ! grep -Fq -- "$message" <<< "$output"; then
    echo "FAIL: $chart did not report: $message" >&2
    echo "$output" >&2
    exit 1
  fi
}

for chart in chart examples/managed-database/chart; do
  images=()
  prefix=hello-kupe
  route_count=1
  if [[ "$chart" != chart ]]; then
    prefix=todo
    route_count=2
    images=(
      --set 'api.image.repository=ghcr.io/example/todo-api,api.image.tag=0.1.0'
      --set 'web.image.repository=ghcr.io/example/todo-web,web.image.tag=0.1.0'
    )
  fi

  expect_hostname "$prefix--c1--acme.kupe.run"
  for value in '' ab; do
    expect_failure 'httpRoute.hostPrefix must be at least 3 characters' \
      --set "httpRoute.hostPrefix=$value"
  done
  expect_hostname 'abc--c1--acme.kupe.run' --set httpRoute.hostPrefix=abc
  expect_failure 'httpRoute.hostPrefix cannot contain --' \
    --set httpRoute.hostPrefix=hello--kupe

  printf -v tenant '%040d' 0
  printf -v cluster '%020d' 0
  expect_failure 'Generated hostname first label exceeds the 63-character limit' \
    --set-string "tenant=$tenant,cluster=$cluster"
  # Exactly 63 characters is valid; one more must fail for either prefix.
  printf -v tenant '%0*d' "$((63 - ${#prefix} - 4 - 2))" 0
  expect_hostname "$prefix--c1--$tenant.kupe.run" --set-string "tenant=$tenant"
  expect_failure 'Generated hostname first label exceeds the 63-character limit' \
    --set-string "tenant=${tenant}0"

  for hostname in '*.kupe.run' '*.run' '*.apps.kupe.run'; do
    expect_failure 'httpRoute.hostname cannot be a wildcard that covers kupe.run names; admission refuses it. Use one exact name.' \
      --set "httpRoute.hostname=$hostname"
  done
  expect_failure 'httpRoute.hostname cannot be a wildcard that covers apps.example.com names; admission refuses it. Use one exact name.' \
    --set 'domain=apps.example.com,httpRoute.hostname=*.example.com'
  for hostname in '*.example.com' '*.notkupe.run' '*.kupe.run.example.com'; do
    expect_hostname "$hostname" --set "httpRoute.hostname=$hostname"
  done
  expect_hostname "$prefix--c1--acme.apps.example.com" --set domain=apps.example.com

  # Explicit names bypass tenant/cluster and generated-prefix requirements.
  for hostname in hello.kupe.cloud '*.example.com'; do
    expect_hostname "$hostname" \
      --set "tenant=,cluster=,httpRoute.hostPrefix=ab--,httpRoute.hostname=$hostname"
  done
  echo "OK: $chart hostname renders and validation errors"
done

chart=chart
images=()
route_count=1
expect_hostname hello.kupe.cloud -f chart/values/mgmt/prod.yaml
echo 'OK: management deployment keeps hello.kupe.cloud'
