#!/bin/bash
# Run in the caller when its private DYLD paths must reach the stamped test bundle.
# Keep both statuses. A failed log cannot hide an earlier failure of the test process.
run_shadowcode_logged_test() {
    local log=${1:?provide a new log path}
    shift
    [[ "$#" -gt 0 && ! -e "$log" && ! -L "$log" ]] || { echo "Need a command and a new log path." >&2; return 2; }
    local pipeline=(0 0)
    "$@" 2>&1 | tee "$log" || pipeline=("${PIPESTATUS[@]}")
    printf 'Test process status %d, log status %d\n' "${pipeline[0]}" "${pipeline[1]}" >&2
    if ((pipeline[0] != 0)); then return "${pipeline[0]}"; fi
    return "${pipeline[1]}"
}

if [[ "$0" == "${BASH_SOURCE[0]}" ]]; then
    set -euo pipefail
    run_shadowcode_logged_test "$@"
fi
