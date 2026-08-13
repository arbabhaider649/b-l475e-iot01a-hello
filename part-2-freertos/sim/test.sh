#!/usr/bin/env bash
# Boot the firmware in Renode (headless) and assert the UART output.
#
# Usage:  sim/test.sh [path-to-renode] [run-seconds]
# Exit code 0 = PASS, 1 = FAIL.
set -u

RENODE="${1:-renode}"
RUN_SECONDS="${2:-5}"
OUT=/tmp/opencode/renode_uart_out.txt
LOG=/tmp/opencode/renode_test.log

cd "$(dirname "$0")" || exit 1

# Renode's CreateFileBackend (see hello.resc) fails if the target
# directory does not exist yet - create it here.
mkdir -p /tmp/opencode

if ! command -v "$RENODE" >/dev/null 2>&1 && [ ! -x "$RENODE" ]; then
    echo "ERROR: Renode not found at '$RENODE'"
    echo "       set it with:  sim/test.sh /path/to/renode"
    exit 1
fi

rm -f "$OUT"

"$RENODE" --disable-xwt -p -P 12345 "$(pwd)/hello.resc" >"$LOG" 2>&1 &
RENODE_PID=$!

# wait for the machine to actually start, then give it run time
for _ in $(seq 1 50); do
    grep -q "Machine started" "$LOG" 2>/dev/null && break
    sleep 0.2
done

sleep "$RUN_SECONDS"
kill "$RENODE_PID" 2>/dev/null
wait "$RENODE_PID" 2>/dev/null

echo "--- UART output captured ---"
cat "$OUT" 2>/dev/null
echo "----------------------------"

PASS=1
if grep -q "Task1" "$OUT" && grep -q "Task2" "$OUT"; then
    echo "PASS: both tasks running"
else
    echo "FAIL: Task1/Task2 output not received"
    PASS=0
fi

if grep -q "FreeRTOS V" "$OUT"; then
    echo "PASS: FreeRTOS banner received"
else
    echo "FAIL: no FreeRTOS banner"
    PASS=0
fi

[ "$PASS" = 1 ] && echo "TEST RESULT: PASS" && exit 0
echo "TEST RESULT: FAIL" && exit 1
