#!/usr/bin/env bash
# Apply this deployment's magpie patches.
#
# route-events-verbose.patch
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
# skip-claude-agent-summary.patch
#
# Claude Code asks a model for a sub-agent's progress ("Describe your most
# recent action in 3-5 words") every few seconds of a sub-agent's run,
# with the sub-agent's whole conversation, for a label in its UI only. The
# patch answers those requests in the gateway itself with a fixed line
# ("Summary is skipped by magpie"), in the Messages API exactly as Claude
# Code reads a reply (whole or streamed), and sends nothing upstream, so
# the quota is kept. The request is still recorded in the usage ledger and
# the Routing page as the AgentSummary it is (agent_summary_inferred),
# answered by magpie and rejected. Claude Code only: the request must be
# an Anthropic Messages one from Claude Code's own headers, so Codex and
# other agents are untouched. No setting: this deployment always skips
# them. The patch touches the gateway's request entry (gateway.go), the
# AgentSummary detector (observe.go), and answeredHere's kind fallback
# (codex_titles.go).
#
# The tests run here, not in the workflow: a patched tree that isn't
# upstream's is exactly the tree a regression hides in, and the step
# this script ends in gates the build — a red here publishes nothing.
# The whole suite, vet first, as upstream's own CI runs it (`make test`
# shape, minus the GUI: nogui is the build the release carries); the
# timeout follows upstream's test.yml (30m per package, the step's own
# cap above it).
set -euo pipefail

apply() {
  local patch=$1 drifted=$2
  if ! git apply --check "../magpie/$patch"; then
    echo "::error::magpie/$patch does not apply — upstream $drifted drifted. Re-generate the patch or drop it."
    exit 1
  fi
  git apply "../magpie/$patch"
}

apply route-events-verbose.patch "route_events.go, trace.go or route_events_test.go"
apply skip-claude-agent-summary.patch "gateway.go, observe.go or codex_titles.go"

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
