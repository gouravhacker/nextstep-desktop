#!/usr/bin/env bash
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "Run as root: sudo $0"
  exit 1
fi

ROOT="${NEXTSTEP_ROOT:-}"

put_file() {
  local mode="$1"
  local path="$2"
  install -Dm"${mode}" /dev/stdin "${ROOT}${path}"
}

echo "==> Installing the NextStep task priority hierarchy"
put_file 0644 /etc/systemd/system/user.slice.d/90-nextstep-priority.conf <<'EOF'
[Slice]
CPUWeight=1000
IOWeight=1000
MemoryLow=256M
EOF

put_file 0644 /etc/systemd/system/nextstep-background.slice <<'EOF'
[Unit]
Description=NextStep low-impact system maintenance

[Slice]
CPUWeight=10
IOWeight=10
ManagedOOMMemoryPressure=kill
ManagedOOMMemoryPressureLimit=55%
EOF

put_file 0644 /etc/systemd/user/app.slice.d/90-nextstep-priority.conf <<'EOF'
[Slice]
CPUWeight=1000
IOWeight=1000
MemoryLow=128M
EOF

put_file 0644 /etc/systemd/user/session.slice.d/90-nextstep-priority.conf <<'EOF'
[Slice]
CPUWeight=1200
IOWeight=1200
MemoryLow=128M
EOF

put_file 0644 /etc/systemd/user/background.slice.d/90-nextstep-priority.conf <<'EOF'
[Slice]
CPUWeight=25
IOWeight=25
MemoryHigh=30%
ManagedOOMMemoryPressure=kill
ManagedOOMMemoryPressureLimit=55%
EOF

put_file 0644 /etc/systemd/user/pipewire.service.d/90-nextstep-priority.conf <<'EOF'
[Service]
CPUWeight=2000
IOWeight=2000
EOF

put_file 0644 /etc/systemd/user/pipewire-pulse.service.d/90-nextstep-priority.conf <<'EOF'
[Service]
CPUWeight=2000
IOWeight=2000
EOF

put_file 0644 /etc/systemd/user/wireplumber.service.d/90-nextstep-priority.conf <<'EOF'
[Service]
CPUWeight=1500
IOWeight=1500
EOF

put_file 0644 /etc/systemd/oomd.conf.d/90-nextstep-priority.conf <<'EOF'
[OOM]
SwapUsedLimit=90%
DefaultMemoryPressureLimit=60%
DefaultMemoryPressureDurationSec=20s
EOF

echo "==> Moving maintenance services behind interactive work"
MAINTENANCE_UNITS=(
  btrfs-scrub@.service
  fstrim.service
  fwupd-refresh.service
  man-db.service
  packagekit.service
  plocate-updatedb.service
  reflector.service
  snapper-cleanup.service
  updatedb.service
)

for unit in "${MAINTENANCE_UNITS[@]}"; do
  put_file 0644 "/etc/systemd/system/${unit}.d/90-nextstep-background.conf" <<'EOF'
[Service]
Slice=nextstep-background.slice
Nice=15
IOSchedulingClass=idle
IOSchedulingPriority=7
CPUWeight=10
IOWeight=10
OOMScoreAdjust=500
EOF
done

put_file 0644 /etc/systemd/system/nextstep-update-download.service.d/90-nextstep-background.conf <<'EOF'
[Service]
Slice=nextstep-background.slice
Nice=19
IOSchedulingClass=idle
IOSchedulingPriority=7
CPUWeight=10
IOWeight=10
OOMScoreAdjust=500
EOF

echo "==> Selecting latency-friendly disk schedulers where supported"
put_file 0644 /etc/udev/rules.d/60-nextstep-io-scheduler.rules <<'EOF'
ACTION=="add|change", SUBSYSTEM=="block", KERNEL=="sd[a-z]", ATTR{queue/rotational}=="1", ATTR{queue/scheduler}="bfq"
ACTION=="add|change", SUBSYSTEM=="block", KERNEL=="sd[a-z]", ATTR{queue/rotational}=="0", ATTR{queue/scheduler}="mq-deadline"
ACTION=="add|change", SUBSYSTEM=="block", KERNEL=="nvme[0-9]n[0-9]", ATTR{queue/scheduler}="none"
EOF

echo "==> Installing an explicit priority launcher for advanced users"
put_file 0755 /usr/local/bin/nextstep-task <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

MODE="${1:-}"
[[ -n "${MODE}" ]] || {
  echo "Usage: nextstep-task {interactive|balanced|background} command [arguments...]"
  exit 2
}
shift
(( $# > 0 )) || {
  echo "Usage: nextstep-task {interactive|balanced|background} command [arguments...]"
  exit 2
}

case "${MODE}" in
  interactive)
    PROPERTIES=(-p CPUWeight=1500 -p IOWeight=1500)
    ;;
  balanced)
    PROPERTIES=(-p CPUWeight=100 -p IOWeight=100)
    ;;
  background)
    PROPERTIES=(-p CPUWeight=10 -p IOWeight=10 -p Nice=15)
    ;;
  *)
    echo "Unknown priority: ${MODE}"
    exit 2
    ;;
esac

if systemctl --user is-system-running >/dev/null 2>&1; then
  exec systemd-run --user --scope --quiet --collect "${PROPERTIES[@]}" -- "$@"
fi

if [[ "${MODE}" == "background" ]]; then
  exec nice -n 15 "$@"
fi
exec "$@"
EOF

if [[ -z "${ROOT}" ]]; then
  systemctl enable systemd-oomd.service
  systemctl daemon-reload
  udevadm control --reload-rules 2>/dev/null || true
fi

echo "Smart task priority policy installed."
