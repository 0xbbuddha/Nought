#!/usr/bin/env bash
# Bring the running shell up to the repo, in one clean reload.
#
#   ./scripts/sync-live.sh            copy what changed, reload, report
#   ./scripts/sync-live.sh --dry-run  only list what would change
#
# Copies quickshell/nothing and scripts into ~/.config, the same trees
# ./install --files writes, but only the files that differ, and in an
# order that cannot leave the shell on a half-copied tree:
#
#   1. new files first - the shell does not watch them yet, so adding
#      them triggers nothing;
#   2. then changed files, the ones it watches, each change starting a
#      reload;
#   3. then one last reload on purpose, once everything is in place, and
#      its log is read back. A reload started mid-copy can fail on a type
#      a later file brings ("X is not a type"); a failed reload leaves the
#      shell on its previous config, so the last one is what counts.
#
# Files the repo no longer has are removed from the live copy, except
# what the machine generates there (compiled shaders, Python caches).
set -euo pipefail

ROOT="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/.." && pwd)"
CONF="${XDG_CONFIG_HOME:-$HOME/.config}"
LIVE_SHELL="$CONF/quickshell/nothing"
DRY=false
[[ "${1:-}" == "--dry-run" ]] && DRY=true

# repo dir -> live dir
PAIRS=("$ROOT/quickshell/nothing:$LIVE_SHELL" "$ROOT/scripts:$CONF/scripts")

generated() {
    case "$1" in
        *.qsb|*/__pycache__/*|*.pyc) return 0 ;;
        *) return 1 ;;
    esac
}

NEW=(); CHANGED=(); GONE=()
for pair in "${PAIRS[@]}"; do
    src="${pair%%:*}" dst="${pair#*:}"
    while IFS= read -r -d '' f; do
        rel="${f#"$src"/}"
        generated "$rel" && continue
        if [[ ! -e "$dst/$rel" ]]; then
            NEW+=("$src/$rel:$dst/$rel")
        elif ! cmp -s "$f" "$dst/$rel"; then
            CHANGED+=("$src/$rel:$dst/$rel")
        fi
    done < <(find "$src" -type f -print0)
    if [[ -d "$dst" ]]; then
        while IFS= read -r -d '' f; do
            rel="${f#"$dst"/}"
            generated "$rel" && continue
            [[ -e "$src/$rel" ]] || GONE+=("$f")
        done < <(find "$dst" -type f -print0)
    fi
done

show() { local p; for p in "$@"; do printf '  %s %s\n' "$MARK" "${p#*:}"; done; }
MARK="+"; show "${NEW[@]+"${NEW[@]}"}"
MARK="~"; show "${CHANGED[@]+"${CHANGED[@]}"}"
for f in "${GONE[@]+"${GONE[@]}"}"; do printf '  - %s\n' "$f"; done

total=$(( ${#NEW[@]} + ${#CHANGED[@]} + ${#GONE[@]} ))
if (( total == 0 )); then
    echo "Live config already matches the repo."
    exit 0
fi
$DRY && { echo "$total file(s) would change (dry run)."; exit 0; }

copy() { local p; for p in "$@"; do install -Dm"$(stat -c %a "${p%%:*}")" "${p%%:*}" "${p#*:}"; done; }
copy "${NEW[@]+"${NEW[@]}"}"
copy "${CHANGED[@]+"${CHANGED[@]}"}"
for f in "${GONE[@]+"${GONE[@]}"}"; do rm -f "$f"; done
echo "$total file(s) synced."

# ── The one reload that counts ───────────────────────────────────────
if ! command -v qs >/dev/null 2>&1 || ! pgrep -x qs >/dev/null 2>&1; then
    echo "No shell running: it will pick this up when it starts."
    exit 0
fi
sleep 1                       # let the reloads the copy started settle
touch "$LIVE_SHELL/shell.qml"
sleep 3

log="$(timeout 5 qs log -p "$LIVE_SHELL" 2>/dev/null || true)"
last="$(awk '/Reloading configuration/{buf=""} {buf=buf $0 "\n"} END{printf "%s", buf}' <<<"$log")"
if grep -qE "ERROR|Failed to load configuration" <<<"$last"; then
    echo "Reload FAILED - the shell is still on its previous config:" >&2
    grep -E "ERROR" <<<"$last" | sed -E 's/\x1b\[[0-9;]*m//g; s/^/  /' >&2
    exit 1
fi
echo "Reloaded cleanly."
