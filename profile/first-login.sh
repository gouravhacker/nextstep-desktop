#!/usr/bin/env bash
set -euo pipefail

STATE_DIR="${XDG_STATE_HOME:-${HOME}/.local/state}/nextstep-os"
DONE_FILE="${STATE_DIR}/welcome-complete"
mkdir -p "${STATE_DIR}"

[[ -e "${DONE_FILE}" ]] && exit 0

set_if_available() {
  local schema="$1"
  local key="$2"
  local value="$3"

  if gsettings writable "${schema}" "${key}" >/dev/null 2>&1; then
    gsettings set "${schema}" "${key}" "${value}" 2>/dev/null || true
  fi
}

configure_search_shortcut() {
  local schema="org.cinnamon.desktop.keybindings"
  local custom="org.cinnamon.desktop.keybindings.custom-keybinding:/org/cinnamon/desktop/keybindings/custom-keybindings/nextstep-search/"
  local current updated

  current="$(gsettings get "${schema}" custom-list 2>/dev/null || printf '[]')"
  if [[ "${current}" != *"'nextstep-search'"* ]]; then
    if [[ "${current}" == "[]" || "${current}" == "@as []" ]]; then
      updated="['nextstep-search']"
    else
      updated="${current%]}"
      updated="${updated}, 'nextstep-search']"
    fi
    set_if_available "${schema}" custom-list "${updated}"
  fi
  set_if_available "${custom}" name "'Search'"
  set_if_available "${custom}" command "'rofi -show drun'"
  set_if_available "${custom}" binding "['<Super>space']"
}

# The live environment applies the visual defaults, then leaves setup to the installer.
if [[ -d /run/archiso ]]; then
  set_if_available org.cinnamon.desktop.interface gtk-theme "'WhiteSur-Dark'"
  set_if_available org.cinnamon.desktop.interface icon-theme "'Papirus-Dark'"
  set_if_available org.cinnamon.theme name "'WhiteSur-Dark'"
  set_if_available org.cinnamon.desktop.wm.preferences theme "'WhiteSur-Dark'"
  set_if_available org.cinnamon.desktop.background picture-uri \
    "'file:///usr/share/backgrounds/nextstep/nextstep-night-desktop.svg'"
  set_if_available org.cinnamon desktop-effects true
  set_if_available org.cinnamon panels-enabled "['1:0:top']"
  set_if_available org.cinnamon panels-height "['1:30']"
  configure_search_shortcut
  exit 0
fi

set_if_available org.cinnamon desktop-effects true
set_if_available org.cinnamon desktop-effects-on-dialogs true
set_if_available org.cinnamon desktop-effects-on-menus true
set_if_available org.cinnamon desktop-effects-workspace true
set_if_available org.cinnamon desktop-effects-map "'scale'"
set_if_available org.cinnamon desktop-effects-close "'fade'"
set_if_available org.cinnamon window-effect-speed 2
set_if_available org.cinnamon startup-animation true
set_if_available org.cinnamon enable-vfade true
set_if_available org.cinnamon.desktop.interface enable-animations true
set_if_available org.cinnamon.desktop.interface gtk-theme "'WhiteSur-Dark'"
set_if_available org.cinnamon.desktop.interface icon-theme "'Papirus-Dark'"
set_if_available org.cinnamon.theme name "'WhiteSur-Dark'"
set_if_available org.cinnamon.desktop.wm.preferences theme "'WhiteSur-Dark'"
set_if_available org.cinnamon.desktop.background picture-uri "'file:///usr/share/backgrounds/nextstep/nextstep-night-desktop.svg'"
set_if_available org.cinnamon.desktop.background picture-options "'zoom'"
set_if_available org.cinnamon panels-enabled "['1:0:top']"
set_if_available org.cinnamon panels-height "['1:30']"
set_if_available org.cinnamon hotcorner-layout "['scale:true:0', 'none:false:0', 'none:false:0', 'desktop:true:0']"
set_if_available org.cinnamon.desktop.wm.preferences button-layout "'close,minimize,maximize:'"
configure_search_shortcut


if command -v zenity >/dev/null 2>&1; then
  if zenity --question \
    --title="Welcome" \
    --width=440 \
    --ok-label="Personalize now" \
    --cancel-label="Use defaults" \
    --text="Your desktop is ready.\n\nNetwork, graphics, audio, touchpad, power, security, and rollback support are configured. Open the Control Center to choose a desktop preset and personalize your system?"; then
    /usr/local/bin/nextstep-customize >/dev/null 2>&1 &
  fi
fi

touch "${DONE_FILE}"
