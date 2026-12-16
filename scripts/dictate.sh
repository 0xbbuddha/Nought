#!/usr/bin/env bash
# Dictation: speak, and the words are typed where the cursor is.
# Local, with whisper.cpp - nothing leaves the machine.
#
#   dictate.sh record        microphone to a wav until SIGTERM (the shell stops it)
#   dictate.sh transcribe    that wav to text on stdout
#   dictate.sh type TEXT     typed into the focused window, and on the clipboard
#   dictate.sh setup [NAME]  download a model once (default: base, ~150 MB)
#
# Exit codes the shell turns into a sentence: 3 no whisper-cli
# (pacman -S whisper-cpp), 4 no model (run setup), 5 nothing was heard.
set -uo pipefail

RUNTIME="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
WAV="$RUNTIME/nothing-dictate.wav"
MODELS="${XDG_DATA_HOME:-$HOME/.local/share}/nothing/whisper"
MODEL="${NOTHING_WHISPER_MODEL:-$MODELS/ggml-base.bin}"
LANG_CODE="${NOTHING_DICTATE_LANG:-auto}"
WHISPER="${NOTHING_WHISPER_CLI:-whisper-cli}"

case "${1:-}" in
  record)
    rm -f "$WAV"
    # 16 kHz mono 16-bit: what whisper wants, no resampling afterwards.
    exec pw-record --rate 16000 --channels 1 --format s16 "$WAV"
    ;;
  transcribe)
    command -v "$WHISPER" >/dev/null 2>&1 || exit 3
    [[ -s "$MODEL" ]] || exit 4
    [[ -s "$WAV" ]] || exit 5
    # -nt: no timestamps, -np: no progress chatter; whisper writes one
    # segment per line, joined back into one sentence here.
    text="$("$WHISPER" -m "$MODEL" -f "$WAV" -l "$LANG_CODE" -nt -np 2>/dev/null \
        | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' \
        | grep -v -E '^\[(BLANK_AUDIO|MUSIC|silence|Silence)\]$' \
        | tr '\n' ' ' | sed -e 's/  */ /g' -e 's/^ //' -e 's/ $//')"
    rm -f "$WAV"
    [[ -n "$text" ]] || exit 5
    printf '%s\n' "$text"
    ;;
  type)
    text="${2:-}"
    [[ -n "$text" ]] || exit 5
    printf '%s' "$text" | wl-copy 2>/dev/null || true
    # wtype can fail where a window refuses virtual input; the clipboard
    # above is the fallback either way.
    wtype -- "$text" 2>/dev/null || exit 6
    ;;
  setup)
    name="${2:-base}"
    mkdir -p "$MODELS"
    url="https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-$name.bin"
    echo "Downloading ggml-$name.bin into $MODELS ..."
    curl -fL --progress-bar -o "$MODELS/ggml-$name.bin.part" "$url" \
        && mv "$MODELS/ggml-$name.bin.part" "$MODELS/ggml-$name.bin" \
        && echo "Done. For another model: NOTHING_WHISPER_MODEL=$MODELS/ggml-$name.bin"
    ;;
  *)
    sed -n '2,12p' "$0" >&2
    exit 2
    ;;
esac
