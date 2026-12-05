#!/usr/bin/env bash
# Apply subagent-task.patch — or, on the older tag tree,
# subagent-task-v2.0.1.patch.
#
# ccline draws one line per running subagent (subagentStatusLine), and a
# `cmd` on those lines was handed the whole tasks[] payload on stdin and
# shared one cache entry (run+cwd+session) with every other task line, so
# all running subagents showed the same reading. The patches hand each
# task's line a payload naming that task alone, and key the command's
# cache entry by the task id, so a command (the magpie-status widget) can
# follow the subagent whose line it is drawing.
#
# The v2.0.1 tag's tree predates #141 (per-session cmd output), whose
# paths() signature the master patch's context carries, so each generation
# keeps its own minimal patch. Tag trees never change — the old patch
# never needs regenerating, only master's does when upstream drifts.
set -euo pipefail

for patch in subagent-task.patch subagent-task-v2.0.1.patch; do
  # a generation that doesn't match is expected to fail; only the last
  # word (the error below) is worth the log
  if git apply --check "../ccline/$patch" 2> /dev/null; then
    git apply "../ccline/$patch"
    echo "applied ccline/$patch"
    exit 0
  fi
done
echo "::error::ccline patches apply to neither this tree — upstream src/metrics/custom.rs, src/state/cmd_cache.rs, src/statusline.rs, src/input.rs, src/cli.rs or src/main.rs drifted. Re-generate subagent-task.patch (master) or drop the patches."
exit 1
