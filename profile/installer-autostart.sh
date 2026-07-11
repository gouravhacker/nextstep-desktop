#!/usr/bin/env bash
set -euo pipefail

# The shared desktop profile is also copied to installed systems. Launch the
# installer automatically only from an ArchISO live session.
[[ -n "${DISPLAY:-}" || -n "${WAYLAND_DISPLAY:-}" ]] || exit 0
[[ -d /run/archiso ]] || exit 0
[[ -x /usr/local/bin/nextstep-setup ]] || exit 0

runtime_dir="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
install -d -m 0700 "${runtime_dir}"
exec 9>"${runtime_dir}/nextstep-installer.lock"
flock -n 9 || exit 0

sleep 2
exec /usr/local/bin/nextstep-setup
