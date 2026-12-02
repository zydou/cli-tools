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
set -euo pipefail

if ! git apply --check ../magpie/route-events-verbose.patch; then
  echo "::error::magpie/route-events-verbose.patch does not apply — upstream route_events.go, trace.go or route_events_test.go drifted. Re-generate the patch or drop it."
  exit 1
fi
git apply ../magpie/route-events-verbose.patch
