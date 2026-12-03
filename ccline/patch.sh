#!/usr/bin/env bash
# Apply cmd-inline.patch — or, on the older tag tree, cmd-inline-v2.0.1.patch.
#
# ccline's cmd items are served stale-while-revalidate: a render shows the
# output stored by the previous background refresh, so a line fed by a
# fast, local source (the magpie-status daemon answers over a Unix socket
# in ~2 ms) is always one render behind. The patches add an `inline` flag
# to the cmd item: with `inline = true` the command runs on every render,
# within what is left of the render's wait budget (≤150 ms), and a run
# that doesn't finish leaves the last stored output standing, as the
# cache would. The default is off, so every other cmd item is unchanged.
#
# The v2.0.1 tag's tree predates #141 (per-session cmd output), whose
# paths() signature the master patch's context carries, so each generation
# keeps its own minimal patch. Tag trees never change — the old patch
# never needs regenerating, only master's does when upstream drifts.
set -euo pipefail

for patch in cmd-inline.patch cmd-inline-v2.0.1.patch; do
  # a generation that doesn't match is expected to fail; only the last
  # word (the error below) is worth the log
  if git apply --check "../ccline/$patch" 2> /dev/null; then
    git apply "../ccline/$patch"
    echo "applied ccline/$patch"
    exit 0
  fi
done
echo "::error::ccline patches apply to neither this tree — upstream src/metrics/custom.rs or src/state/cmd_cache.rs drifted. Re-generate cmd-inline.patch (master) or drop the patches."
exit 1
