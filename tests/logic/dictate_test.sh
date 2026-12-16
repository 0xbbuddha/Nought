#!/usr/bin/env bash
# dictate.sh's transcribe and type, against fake whisper-cli, wtype and wl-copy.
set -euo pipefail
DICTATE="$1"
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT
export XDG_RUNTIME_DIR="$WORK" XDG_DATA_HOME="$WORK/data" PATH="$WORK/bin:$PATH"
mkdir -p "$WORK/bin"
run() { set +e; out="$("$DICTATE" "$@" 2>/dev/null)"; code=$?; set -e; }

# No whisper-cli: 3. Pointed at one that does not exist, so the check
# holds on a machine that has the real whisper-cpp installed.
NOTHING_WHISPER_CLI="$WORK/bin/no-such-whisper" run transcribe; [[ $code -eq 3 ]] || { echo "want 3 without whisper-cli, got $code"; exit 1; }

cat > "$WORK/bin/whisper-cli" <<'F'
#!/usr/bin/env bash
printf '  Bonjour, ceci est un test.  \n[BLANK_AUDIO]\n and a second   segment \n'
F
chmod +x "$WORK/bin/whisper-cli"
export NOTHING_WHISPER_CLI="$WORK/bin/whisper-cli"   # the fake, not /usr/bin's
run transcribe; [[ $code -eq 4 ]] || { echo "want 4 without a model, got $code"; exit 1; }

mkdir -p "$WORK/data/nothing/whisper"; echo model > "$WORK/data/nothing/whisper/ggml-base.bin"
run transcribe; [[ $code -eq 5 ]] || { echo "want 5 without a recording, got $code"; exit 1; }

echo audio > "$WORK/nothing-dictate.wav"
run transcribe
[[ $code -eq 0 && "$out" == "Bonjour, ceci est un test. and a second segment" ]] \
    || { echo "segments not joined cleanly: [$out] ($code)"; exit 1; }
[[ ! -e "$WORK/nothing-dictate.wav" ]] || { echo "the recording should be gone"; exit 1; }

# Only silence: 5, not an empty string typed.
echo audio > "$WORK/nothing-dictate.wav"
printf '#!/usr/bin/env bash\nprintf "[BLANK_AUDIO]\\n"\n' > "$WORK/bin/whisper-cli"
run transcribe; [[ $code -eq 5 ]] || { echo "want 5 for silence, got $code"; exit 1; }

# type: argv, never through a shell; on the clipboard too.
printf '#!/usr/bin/env bash\nprintf "%%s" "$2" > "%s/typed"\n' "$WORK" > "$WORK/bin/wtype"
printf '#!/usr/bin/env bash\ncat > "%s/clip"\n' "$WORK" > "$WORK/bin/wl-copy"
chmod +x "$WORK/bin/"*
run type 'a "quoted" $(rm -rf ~) text'
[[ $code -eq 0 && "$(cat "$WORK/typed")" == 'a "quoted" $(rm -rf ~) text' ]] || { echo "typed text altered"; exit 1; }
[[ "$(cat "$WORK/clip")" == 'a "quoted" $(rm -rf ~) text' ]] || { echo "clipboard text altered"; exit 1; }
run type ''; [[ $code -eq 5 ]] || { echo "empty text should not be typed"; exit 1; }

echo "dictate: errors, segment joining, silence, typing ok"
