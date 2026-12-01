#!/usr/bin/env bash
# Does the working tree survive a live reload?
#
#   ./scripts/check-reload.sh            starting from main
#   ./scripts/check-reload.sh <ref>      starting from any other commit
#
# check-qml.sh compiles every file from scratch, and a running shell is
# not from scratch: it already holds the types it loaded at start, and
# twice a change that compiled cleanly was refused on reload ("Jet is not
# a type", "Zone is not a type"). This replays exactly that: start the
# shell from <ref>, lay the working tree over it the way sync-live.sh
# does (new files, then changed ones), reload, and read the log.
#
# Runs a real second shell for about fifteen seconds, so its bar and
# windows show up on screen meanwhile. Its HOME is a throwaway
# directory: your config is never read or written.
set -euo pipefail

ROOT="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/.." && pwd)"
REF="${1:-main}"

command -v qs >/dev/null 2>&1 || { echo "qs (quickshell) not found" >&2; exit 2; }
[[ -n "${WAYLAND_DISPLAY:-}" ]] || { echo "Needs a Wayland session" >&2; exit 2; }

WORK="$(mktemp -d)"
PID=""
# The whole process group, not just qs: the shell's own helpers (the
# brightness watcher and the like) outlived a plain kill and stayed on.
cleanup() { [[ -n "$PID" ]] && kill -- -"$PID" 2>/dev/null; rm -rf "$WORK"; }
trap cleanup EXIT

SHELL_DIR="$WORK/quickshell/nothing"
git -C "$ROOT" archive "$REF" quickshell/nothing | tar -x -C "$WORK"
ln -s "$ROOT/scripts" "$WORK/scripts"   # shellPath("../../scripts/...")
mkdir -p "$WORK/home"
LOG="$WORK/qs.log"

# Clean output: no colour codes to match around.
strip() { sed -E 's/\x1b\[[0-9;]*m//g' "$LOG"; }
wait_for() {   # pattern, seconds
    local n=$(( $2 * 4 ))
    while (( n-- > 0 )); do
        strip | grep -qE "$1" && return 0
        sleep 0.25
    done
    return 1
}

HOME="$WORK/home" setsid qs -p "$SHELL_DIR" >"$LOG" 2>&1 &
PID=$!
if ! wait_for "Configuration Loaded|Failed to load configuration" 20 \
        || strip | grep -q "Failed to load configuration"; then
    echo "FAIL: $REF itself does not load:" >&2
    strip | grep -E "ERROR" | sed 's/^/  /' >&2
    exit 1
fi

# Over it: new files first, then the changed ones, like sync-live.sh.
SRC="$ROOT/quickshell/nothing"
new=0 changed=0
while IFS= read -r -d '' f; do
    rel="${f#"$SRC"/}"
    [[ -e "$SHELL_DIR/$rel" ]] && continue
    install -Dm644 "$f" "$SHELL_DIR/$rel"; new=$((new + 1))
done < <(find "$SRC" -type f ! -name '*.qsb' -print0)
while IFS= read -r -d '' f; do
    rel="${f#"$SRC"/}"
    cmp -s "$f" "$SHELL_DIR/$rel" && continue
    install -Dm644 "$f" "$SHELL_DIR/$rel"; changed=$((changed + 1))
done < <(find "$SRC" -type f ! -name '*.qsb' -print0)
echo "Over $REF: $new new, $changed changed file(s)."

sleep 1
loads_before=$(strip | grep -c "Reloading configuration" || true)
touch "$SHELL_DIR/shell.qml"
n=40
while (( n-- > 0 )); do
    (( $(strip | grep -c "Reloading configuration" || true) > loads_before )) && break
    sleep 0.25
done
sleep 3

last="$(strip | awk '/Reloading configuration/{buf=""} {buf=buf $0 "\n"} END{printf "%s", buf}')"
if grep -qE "ERROR|Failed to load configuration" <<<"$last"; then
    echo "FAIL: the reload is refused:" >&2
    grep -E "ERROR" <<<"$last" | sed 's/^/  /' >&2
    exit 1
fi
echo "OK: reloads cleanly over $REF."
