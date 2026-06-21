#!/usr/bin/env bash
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "Run as root: sudo $0"
  exit 1
fi

echo "==> Configuring fast reconnect and non-blocking boot"
install -Dm0644 /dev/stdin /etc/NetworkManager/conf.d/90-nextstep-connectivity.conf <<'EOF'
[main]
wifi.backend=iwd

[connection]
autoconnect-retries=3
auth-retries=2
EOF
systemctl disable NetworkManager-wait-online.service 2>/dev/null || true

echo "==> Configuring suspend and resume policy"
install -Dm0644 /dev/stdin /etc/systemd/sleep.conf.d/90-nextstep-sleep.conf <<'EOF'
[Sleep]
AllowSuspend=yes
AllowHibernation=no
AllowSuspendThenHibernate=no
SuspendState=mem
EOF

echo "==> Configuring low-impact background update downloads"
install -Dm0755 /opt/nextstep-os/update-control.sh /usr/local/sbin/nextstep-update
install -Dm0644 /dev/stdin /etc/systemd/system/nextstep-update-download.service <<'EOF'
[Unit]
Description=Download system updates without installing them
After=network-online.target
ConditionACPower=true

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/nextstep-update download
Nice=19
IOSchedulingClass=idle
CPUWeight=10
IOWeight=10
EOF

install -Dm0644 /dev/stdin /etc/systemd/system/nextstep-update-download.timer <<'EOF'
[Unit]
Description=Check for downloadable updates while idle and charging

[Timer]
OnBootSec=20min
OnUnitActiveSec=24h
RandomizedDelaySec=2h
Persistent=true

[Install]
WantedBy=timers.target
EOF

systemctl enable nextstep-update-download.timer

echo "==> Configuring reversible Btrfs package transactions"
if findmnt -n -o FSTYPE / | grep -qx btrfs; then
  if ! snapper -c root get-config >/dev/null 2>&1; then
    if mountpoint -q /.snapshots &&
      [[ -f /usr/share/snapper/config-templates/default ]]; then
      install -d /etc/snapper/configs
      cp /usr/share/snapper/config-templates/default /etc/snapper/configs/root
      sed -i 's|^SUBVOLUME=.*|SUBVOLUME="/"|' /etc/snapper/configs/root
      install -Dm0644 /dev/stdin /etc/conf.d/snapper <<'EOF'
SNAPPER_CONFIGS="root"
EOF
    else
      snapper -c root create-config / || true
    fi
  fi
  systemctl enable snapper-cleanup.timer
fi

systemctl daemon-reload
