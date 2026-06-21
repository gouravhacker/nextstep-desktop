#!/usr/bin/env bash
set -euo pipefail

ROOT="${NEXTSTEP_ROOT:-}"
ACTION="${1:-status}"
if [[ "${ACTION}" == "status" && -z "${ROOT}" ]]; then
  if systemctl is-active --quiet nextstep-responsive-scheduler.service; then
    echo "adaptive"
  else
    echo "standard"
  fi
  exit 0
fi

if [[ "${EUID}" -ne 0 ]]; then
  echo "Run through pkexec or sudo."
  exit 1
fi

CONFIG_PATH="/etc/default/nextstep-scheduler"
UNIT_PATH="/etc/systemd/system/nextstep-responsive-scheduler.service"

put_file() {
  local mode="$1"
  local path="$2"
  install -Dm"${mode}" /dev/stdin "${ROOT}${path}"
}

install_policy() {
  put_file 0644 "${CONFIG_PATH}" <<'EOF'
NEXTSTEP_SCHEDULER_FLAGS=--autopilot
EOF

  put_file 0644 "${UNIT_PATH}" <<'EOF'
[Unit]
Description=NextStep latency-aware desktop scheduler
Documentation=https://github.com/sched-ext/scx/tree/main/scheds/rust/scx_lavd
ConditionPathIsDirectory=/sys/kernel/sched_ext
ConditionPathExists=/usr/bin/scx_lavd
After=power-profiles-daemon.service
StartLimitIntervalSec=60
StartLimitBurst=2

[Service]
Type=simple
EnvironmentFile=/etc/default/nextstep-scheduler
ExecStart=/bin/bash -c 'exec /usr/bin/scx_lavd ${NEXTSTEP_SCHEDULER_FLAGS}'
Restart=on-failure
RestartSec=5
Nice=-5
OOMScoreAdjust=-500
ProtectHome=true
ProtectSystem=strict
PrivateTmp=true
ProtectKernelModules=true
ProtectKernelLogs=true
ProtectControlGroups=true
LockPersonality=true
RestrictSUIDSGID=true

[Install]
WantedBy=multi-user.target
EOF
}

set_flags() {
  local flags="$1"
  install -Dm0644 /dev/stdin "${CONFIG_PATH}" <<EOF
NEXTSTEP_SCHEDULER_FLAGS=${flags}
EOF
  systemctl daemon-reload
  systemctl restart nextstep-responsive-scheduler.service
}

enable_scheduler() {
  local flags="${1:---autopilot}"

  if [[ ! -d /sys/kernel/sched_ext ]]; then
    echo "This kernel does not expose sched_ext. The Linux ZEN scheduler remains active."
    exit 3
  fi

  if ! command -v scx_lavd >/dev/null 2>&1; then
    pacman -S --needed --noconfirm scx-scheds
  fi

  install_policy
  install -Dm0644 /dev/stdin "${CONFIG_PATH}" <<EOF
NEXTSTEP_SCHEDULER_FLAGS=${flags}
EOF
  systemctl daemon-reload
  if ! systemctl enable --now nextstep-responsive-scheduler.service; then
    systemctl disable --now nextstep-responsive-scheduler.service 2>/dev/null || true
    echo "The adaptive scheduler could not start. The Linux ZEN scheduler is still active."
    exit 4
  fi
  sleep 2
  if ! systemctl is-active --quiet nextstep-responsive-scheduler.service; then
    systemctl disable --now nextstep-responsive-scheduler.service 2>/dev/null || true
    echo "The adaptive scheduler stopped during startup. The Linux ZEN scheduler is still active."
    exit 4
  fi
  echo "Latency-aware scheduling is active."
}

if [[ -n "${ROOT}" ]]; then
  install_policy
  exit 0
fi

case "${ACTION}" in
  install)
    install_policy
    systemctl daemon-reload
    ;;
  enable|adaptive|auto)
    enable_scheduler --autopilot
    ;;
  performance)
    if systemctl is-enabled --quiet nextstep-responsive-scheduler.service &&
      command -v scx_lavd >/dev/null 2>&1; then
      set_flags --performance
    fi
    ;;
  balanced)
    if systemctl is-enabled --quiet nextstep-responsive-scheduler.service &&
      command -v scx_lavd >/dev/null 2>&1; then
      set_flags --autopilot
    fi
    ;;
  disable|standard)
    systemctl disable --now nextstep-responsive-scheduler.service 2>/dev/null || true
    echo "The standard Linux ZEN scheduler is active."
    ;;
  *)
    echo "Usage: $0 {install|adaptive|standard|performance|balanced|status}"
    exit 2
    ;;
esac
