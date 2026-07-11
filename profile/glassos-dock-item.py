#!/usr/bin/env python3
import json
import os
import subprocess
import sys


APPS = {
    "drawer": {
        "label": "Apps",
        "launch": ["/usr/local/bin/glassos-open-drawer"],
        "always_visible": True,
    },
    "firefox": {
        "label": "Web",
        "launch": ["gtk-launch", "firefox.desktop"],
        "desktop": "firefox.desktop",
        "classes": {"firefox", "org.mozilla.firefox"},
    },
    "files": {
        "label": "Files",
        "launch": ["gtk-launch", "nemo.desktop"],
        "desktop": "nemo.desktop",
        "classes": {"nemo", "Nemo"},
    },
    "terminal": {
        "label": "Term",
        "launch": ["gtk-launch", "org.gnome.Terminal.desktop"],
        "desktop": "org.gnome.Terminal.desktop",
        "classes": {"org.gnome.Terminal", "org.gnome.Terminal.Preferences", "gnome-terminal-server"},
    },
    "appcenter": {
        "label": "Store",
        "launch": ["/usr/local/bin/glassos-open-app-center"],
        "classes": {"glassos-shell"},
    },
    "settings": {
        "label": "Control",
        "launch": ["/usr/local/bin/glassos-control-center"],
        "always_visible": True,
    },
    "gaming": {
        "label": "Game",
        "launch": ["/usr/local/bin/nextstep-gaming-mode", "toggle"],
        "always_visible": True,
    },
    "windows": {
        "label": "Windows",
        "launch": ["/usr/local/bin/nextstep-windows-apps"],
        "desktop": "nextstep-windows-apps.desktop",
        "classes": {"yad", "zenity", "wine"},
        "always_visible": True,
    },
    "power": {
        "label": "Power",
        "launch": ["/usr/local/bin/glassos-power-menu"],
        "always_visible": True,
    },
}


def run(args):
    return subprocess.run(args, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, check=False)


def read_json(args, default):
    result = run(args)
    if result.returncode != 0 or not result.stdout.strip():
        return default
    try:
        return json.loads(result.stdout)
    except json.JSONDecodeError:
        return default


def active_window():
    return read_json(["hyprctl", "-j", "activewindow"], {})


def active_workspace_id():
    data = read_json(["hyprctl", "-j", "activeworkspace"], {})
    workspace_id = data.get("id")
    return workspace_id if isinstance(workspace_id, int) and workspace_id > 0 else 1


def clients():
    return read_json(["hyprctl", "-j", "clients"], [])


def matches(app_id, client):
    app = APPS[app_id]
    classes = app.get("classes", set())
    client_classes = {
        str(client.get("class", "")),
        str(client.get("initialClass", "")),
    }
    return any(item and item in classes for item in client_classes)


def app_clients(app_id):
    return [client for client in clients() if matches(app_id, client)]


def focus_client(address):
    run(["hyprctl", "dispatch", "focuswindow", f"address:{address}"])


def move_client(address, workspace):
    run(["hyprctl", "dispatch", "movetoworkspacesilent", f"{workspace},address:{address}"])


def launch(app_id):
    subprocess.Popen(APPS[app_id]["launch"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def activate(app_id):
    if app_id in {"drawer", "settings", "gaming", "power"}:
        launch(app_id)
        return 0

    found = app_clients(app_id)
    if not found:
        launch(app_id)
        return 0

    active = active_window()
    active_address = active.get("address")
    visible = [client for client in found if not str(client.get("workspace", {}).get("name", "")).startswith("special:")]
    hidden = [client for client in found if str(client.get("workspace", {}).get("name", "")).startswith("special:")]

    if hidden:
        client = hidden[0]
        move_client(client["address"], str(active_workspace_id()))
        focus_client(client["address"])
        return 0

    if active_address and any(client.get("address") == active_address for client in visible):
        move_client(active_address, "special:minimized")
        return 0

    client = visible[0]
    focus_client(client["address"])
    return 0


def close_windows(app_id, force=False):
    for client in app_clients(app_id):
        address = client.get("address")
        if not address:
            continue
        if force:
            run(["hyprctl", "dispatch", "killwindow", f"address:{address}"])
        else:
            run(["hyprctl", "dispatch", "closewindow", f"address:{address}"])


def menu(app_id):
    theme = "/etc/rofi/nextstep-spotlight.rasi"
    entries = ["Open"]
    if app_id not in {"drawer", "settings", "gaming", "power", "windows"}:
        entries.append("New window")
    if app_clients(app_id):
        entries.extend(["Close windows", "Force quit"])
    entries.extend(["Pinning coming soon", "Cancel"])
    menu_input = "\n".join(entries) + "\n"
    result = subprocess.run(
        ["rofi", "-dmenu", "-i", "-p", APPS[app_id]["label"], "-theme", theme],
        input=menu_input,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL,
        check=False,
    )
    choice = result.stdout.strip()
    if choice == "Open":
        activate(app_id)
    elif choice == "New window":
        launch(app_id)
    elif choice == "Close windows":
        close_windows(app_id, force=False)
    elif choice == "Force quit":
        close_windows(app_id, force=True)
    elif choice == "Pinning coming soon":
        run(["notify-send", "GlassOS Dock", "Dock pinning is planned but not finished yet."])
    return 0


def state(app_id):
    app = APPS[app_id]
    classes = []
    tooltip = app["label"]
    if app_id not in {"drawer", "settings", "gaming", "power"}:
        found = app_clients(app_id)
        if found:
            classes.append("running")
            tooltip = f"{app['label']} running"
            active = active_window()
            if any(client.get("address") == active.get("address") for client in found):
                classes.append("active")
    if app_id == "gaming":
        state_file = os.path.join(
            os.environ.get("XDG_STATE_HOME", os.path.join(os.path.expanduser("~"), ".local", "state")),
            "nextstep-os",
            "gaming",
            "active",
        )
        if os.path.exists(state_file):
            classes.append("active")
            tooltip = "Gaming mode active"
    payload = {
        "text": app["label"],
        "tooltip": tooltip,
        "class": " ".join(classes) if classes else "idle",
    }
    json.dump(payload, sys.stdout)
    return 0


def usage():
    print("Usage: glassos-dock-item {state|activate|menu} app_id", file=sys.stderr)
    return 2


def main():
    if len(sys.argv) != 3:
        return usage()
    action, app_id = sys.argv[1], sys.argv[2]
    if app_id not in APPS:
        return usage()
    if action == "state":
        return state(app_id)
    if action == "activate":
        return activate(app_id)
    if action == "menu":
        return menu(app_id)
    return usage()


if __name__ == "__main__":
    raise SystemExit(main())
