#!/usr/bin/env bash
# Apply route-events-verbose.patch.
#
# magpie's route-events feed is anonymous by upstream design (#3387): its
# routeActivity carries no session id, and a reply's running bytes/token
# counts (live.go) are told to the GUI's trace alone — never over HTTP.
#
# The patch opts this deployment in: routeActivity gains session/kind and
# the running bytes/contentAt/estTok, and trace.liveBytes broadcasts a
# route_progress event on the SSE stream at most once every 500 ms while
# a reply streams (never kept in the ring, so reconnects take a snapshot
# instead of replaying progress). The consumer is the local magpie-status
# daemon. The one test change renames a fixture's session id so the
# existing privacy assertions (private-account/email/folder/error) keep
# passing while the session itself is told on purpose.
#
# The tests run here, not in the workflow: a patched tree that isn't
# upstream's is exactly the tree a regression hides in, and the step
# this script ends in gates the build — a red here publishes nothing.
# The whole suite, vet first, as upstream's own CI runs it (`make test`
# shape, minus the GUI: nogui is the build the release carries); the
# timeout follows upstream's test.yml (30m per package, the step's own
# cap above it).
set -euo pipefail

if ! git apply --check ../magpie/route-events-verbose.patch; then
  echo "::error::magpie/route-events-verbose.patch does not apply — upstream route_events.go, trace.go or route_events_test.go drifted. Re-generate the patch or drop it."
  exit 1
fi
git apply ../magpie/route-events-verbose.patch

echo "::group::go vet"
CGO_ENABLED=0 go vet -tags nogui,grpcnotrace ./...
echo "::endgroup::"
# internal/gateway apart, as upstream's test.yml runs it: the heaviest
# package (4k+ tests, t.Setenv rules out t.Parallel, serial), which a
# 30m timeout has seen run past on a slow machine. Everything else in
# one go; both must be green for the build to go on.
echo "::group::go test (internal/gateway)"
CGO_ENABLED=0 go test -tags nogui,grpcnotrace -timeout 45m ./internal/gateway/
echo "::endgroup::"
echo "::group::go test (the rest)"
mapfile -t pkgs < <(go list -tags nogui,grpcnotrace ./... | grep -v '/internal/gateway$')
CGO_ENABLED=0 go test -tags nogui,grpcnotrace -timeout 30m "${pkgs[@]}"
echo "::endgroup::"
