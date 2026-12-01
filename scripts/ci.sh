#!/usr/bin/env bash
# The checks a pull request must pass, the same on GitHub and at home.
#
#   docker run --rm -v "$PWD:/src:ro" archlinux:latest bash /src/scripts/ci.sh
#
# Inside a bare Arch container: installs Quickshell and sway, starts sway
# headless, then runs check-qml.sh and tests/logic. The compositor is not
# optional: without one Quickshell has no panel-window backend, and every
# PanelWindow file fails with that message instead of its real error
# (checked: a bad property in Session.qml was hidden behind it).
set -euo pipefail

SRC="${1:-/src}"

if [[ $EUID -eq 0 ]]; then
    # qt6-multimedia: the voice bar imports QtMultimedia.
    pacman -Syu --noconfirm --needed quickshell qt6-multimedia sway nodejs python python-pillow git >/dev/null
    # sway will not run as root: everything below as a plain user, on a
    # copy of the repo, so a read-only mount is fine.
    # Arch's sway carries a file capability (cap_sys_nice), and a container
    # without that capability is refused the exec outright ("Operation not
    # permitted"). A plain copy drops it; headless sway does not need it.
    cp /usr/bin/sway /usr/local/bin/sway-ci
    id ci >/dev/null 2>&1 || useradd -m ci
    install -d -o ci /home/ci/repo
    cp -a "$SRC"/. /home/ci/repo/
    chown -R ci /home/ci/repo
    exec runuser -u ci -- bash /home/ci/repo/scripts/ci.sh /home/ci/repo
fi

cd "$SRC"
export XDG_RUNTIME_DIR
XDG_RUNTIME_DIR="$(mktemp -d)"
chmod 700 "$XDG_RUNTIME_DIR"
WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 WLR_RENDERER=pixman \
    /usr/local/bin/sway-ci -c /dev/null >"$XDG_RUNTIME_DIR/sway.log" 2>&1 &
sock=""
for _ in $(seq 50); do
    sock="$(ls "$XDG_RUNTIME_DIR" | grep -m1 -E '^wayland-[0-9]+$' || true)"
    [[ -n "$sock" ]] && break
    sleep 0.2
done
if [[ -z "$sock" ]]; then
    echo "headless sway did not start:" >&2
    cat "$XDG_RUNTIME_DIR/sway.log" >&2
    exit 1
fi
export WAYLAND_DISPLAY="$sock"

echo "── check-qml"
QML_CHECK_TIMEOUT=600 bash scripts/check-qml.sh
echo "── tests/logic"
bash tests/logic/run.sh
