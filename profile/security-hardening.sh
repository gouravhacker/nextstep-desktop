#!/usr/bin/env bash
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "Run as root: sudo $0"
  exit 1
fi

echo "==> Applying secure file creation defaults"
install -Dm0644 /dev/stdin /etc/profile.d/90-nextstep-security.sh <<'EOF'
umask 027
EOF

echo "==> Applying kernel and network hardening"
install -Dm0644 /dev/stdin /etc/sysctl.d/95-nextstep-security.conf <<'EOF'
# Kernel information exposure and debugging
kernel.kptr_restrict = 2
kernel.dmesg_restrict = 1
kernel.yama.ptrace_scope = 1
kernel.perf_event_paranoid = 3
kernel.unprivileged_bpf_disabled = 1
kernel.kexec_load_disabled = 1
kernel.sysrq = 0

# Safer process and filesystem behavior
fs.protected_fifos = 2
fs.protected_regular = 2
fs.protected_hardlinks = 1
fs.protected_symlinks = 1
fs.suid_dumpable = 0

# IPv4 anti-spoofing and redirect protection
net.ipv4.conf.all.rp_filter = 1
net.ipv4.conf.default.rp_filter = 1
net.ipv4.conf.all.accept_redirects = 0
net.ipv4.conf.default.accept_redirects = 0
net.ipv4.conf.all.secure_redirects = 0
net.ipv4.conf.default.secure_redirects = 0
net.ipv4.conf.all.send_redirects = 0
net.ipv4.conf.default.send_redirects = 0
net.ipv4.icmp_echo_ignore_broadcasts = 1
net.ipv4.icmp_ignore_bogus_error_responses = 1
net.ipv4.tcp_syncookies = 1

# IPv6 redirect protection; IPv6 itself remains enabled
net.ipv6.conf.all.accept_redirects = 0
net.ipv6.conf.default.accept_redirects = 0
EOF

echo "==> Disabling uncommon network protocol modules"
install -Dm0644 /dev/stdin /etc/modprobe.d/90-nextstep-rare-protocols.conf <<'EOF'
install dccp /usr/bin/false
install rds /usr/bin/false
install tipc /usr/bin/false
EOF

echo "==> Disabling persistent core dumps"
install -Dm0644 /dev/stdin /etc/systemd/coredump.conf.d/90-nextstep-security.conf <<'EOF'
[Coredump]
Storage=none
ProcessSizeMax=0
EOF

echo "==> Allowing Waydroid's private DNS runtime under AppArmor"
install -Dm0644 /dev/stdin /etc/apparmor.d/local/usr.sbin.dnsmasq <<'EOF'
@{run}/waydroid-lxc/ r,
@{run}/waydroid-lxc/* rw,
EOF

echo "==> Hardening SSH defaults without enabling the server"
install -Dm0600 /dev/stdin /etc/ssh/sshd_config.d/90-nextstep-security.conf <<'EOF'
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitEmptyPasswords no
X11Forwarding no
AllowAgentForwarding no
AllowTcpForwarding no
PermitTunnel no
MaxAuthTries 3
LoginGraceTime 30
ClientAliveInterval 300
ClientAliveCountMax 2
EOF

echo "==> Adding AppArmor to kernel command line when a managed command line exists"
LSM_ARG="lsm=landlock,lockdown,yama,integrity,apparmor,bpf"
if [[ -f /etc/kernel/cmdline ]]; then
  if ! grep -qw 'apparmor' /etc/kernel/cmdline; then
    sed -i "s|$| ${LSM_ARG}|" /etc/kernel/cmdline
  fi
elif [[ -f /etc/default/grub ]]; then
  if ! grep -q 'apparmor' /etc/default/grub; then
    sed -i "s|^GRUB_CMDLINE_LINUX_DEFAULT=\"|GRUB_CMDLINE_LINUX_DEFAULT=\"${LSM_ARG} |" /etc/default/grub
  fi
  if command -v grub-mkconfig >/dev/null 2>&1 && [[ -d /boot/grub ]]; then
    grub-mkconfig -o /boot/grub/grub.cfg
  fi
else
  echo "WARNING: Add this kernel argument to the boot loader manually:"
  echo "  ${LSM_ARG}"
fi

echo "==> Enabling firewall, mandatory access control, auditing, and updates"
systemctl enable firewalld.service
systemctl enable apparmor.service
systemctl enable auditd.service
systemctl enable fstrim.timer
systemctl enable systemd-timesyncd.service

echo "==> Setting firewalld's default zone"
if [[ "$(firewall-offline-cmd --get-default-zone)" != "public" ]]; then
  firewall-offline-cmd --set-default-zone=public
fi

echo "==> Preparing USBGuard policy without enabling it automatically"
install -d -m0700 /etc/usbguard
if command -v usbguard >/dev/null 2>&1; then
  usbguard generate-policy > /etc/usbguard/rules.conf
  chmod 0600 /etc/usbguard/rules.conf
fi

echo "==> Restricting sensitive configuration permissions"
chmod 0600 /etc/ssh/sshd_config.d/90-nextstep-security.conf
chmod 0644 /etc/sysctl.d/95-nextstep-security.conf

echo "==> Reloading sysctl settings"
sysctl --system

cat <<'EOF'

Security baseline applied.

Deliberately not automated:
- LUKS2 full-disk encryption: requires selecting the correct target disk.
- Secure Boot key enrollment: wrong keys can make firmware or boot paths unusable.
- TPM2 enrollment: must be bound to the final encrypted volume and boot state.
- USBGuard service enablement: review /etc/usbguard/rules.conf first.
- SSH server enablement: remains off unless the owner explicitly enables it.
- Bluetooth, printing, and Docker: remain off until explicitly needed.

Verify after reboot:
  aa-status
  firewall-cmd --state
  auditctl -s
  arch-audit
  bootctl
  sbctl status
EOF
