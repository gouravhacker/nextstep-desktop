#!/usr/bin/env python3
import configparser
import os
import subprocess
import sys
from pathlib import Path


THEME = "/etc/rofi/nextstep-spotlight.rasi"
APP_DIRS = [
    Path("/usr/share/applications"),
    Path.home() / ".local/share/applications",
]
ACTION_ICON = "system-run"

PINNED = [
    "firefox.desktop",
    "nemo.desktop",
    "org.gnome.Terminal.desktop",
    "glassos-app-center.desktop",
    "nextstep-customize.desktop",
]

SMART_ACTIONS = [
    ("Resume Work", "Reopen the main work apps", "resume", ACTION_ICON),
    ("Open Terminal Workspace", "Start GNOME Terminal", "terminal", "org.gnome.Terminal"),
    ("Gaming Mode", "Toggle maximum game performance", "gaming", "nextstep-gaming"),
    ("Install Windows App", "Open the Windows Apps Center", "windows", "nextstep-windows"),
    ("Update System", "Open the App Center", "updates", "system-software-install"),
    ("System Cleanup", "Open Disk Usage Analyzer", "cleanup", "org.gnome.baobab"),
]


def desktop_entry(path: Path):
    parser = configparser.RawConfigParser(interpolation=None)
    try:
        parser.read(path, encoding="utf-8")
    except Exception:
        return None
    if not parser.has_section("Desktop Entry"):
        return None
    section = parser["Desktop Entry"]
    if section.get("Type") != "Application":
        return None
    if section.get("NoDisplay", "false").lower() == "true":
        return None
    name = section.get("Name", path.stem)
    icon = section.get("Icon", "application-x-executable")
    comment = section.get("Comment", "")
    desktop_id = path.name
    categories = section.get("Categories", "")
    exec_line = section.get("Exec", "")
    return {
        "name": name,
        "icon": icon,
        "comment": comment,
        "desktop_id": desktop_id,
        "categories": categories,
        "exec": exec_line,
    }


def load_apps():
    apps = {}
    for directory in APP_DIRS:
        if not directory.is_dir():
            continue
        for path in sorted(directory.glob("*.desktop")):
            entry = desktop_entry(path)
            if entry:
                apps[entry["desktop_id"]] = entry
    return apps


def print_entry(text, icon=None, info=None, nonselectable=False, urgent=False):
    fields = []
    if icon:
        fields.extend(["icon", icon])
    if info:
        fields.extend(["info", info])
    if nonselectable:
        fields.extend(["nonselectable", "true"])
    if urgent:
        fields.extend(["urgent", "true"])
    if fields:
        suffix = "".join(f"\0{fields[index]}\x1f{fields[index + 1]}" for index in range(0, len(fields), 2))
        print(f"{text}{suffix}")
    else:
        print(text)


def show():
    apps = load_apps()

    print_entry("Smart Actions", nonselectable=True)
    for name, description, action_id, icon in SMART_ACTIONS:
        print_entry(f"{name} - {description}", icon=icon, info=f"action:{action_id}")

    print_entry("Pinned Apps", nonselectable=True)
    for desktop_id in PINNED:
        app = apps.get(desktop_id)
        if app:
            print_entry(f"{app['name']} - {app['comment']}".rstrip(" -"), icon=app["icon"], info=f"desktop:{desktop_id}")

    print_entry("All Applications", nonselectable=True)
    for app in sorted(apps.values(), key=lambda item: item["name"].lower()):
        detail = app["comment"] or app["categories"].replace(";", " ").strip()
        label = f"{app['name']} - {detail}".rstrip(" -")
        print_entry(label, icon=app["icon"], info=f"desktop:{app['desktop_id']}")


def launch_desktop(desktop_id):
    if shutil_which("gtk-launch"):
        subprocess.Popen(["gtk-launch", desktop_id], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return
    entry = load_apps().get(desktop_id)
    if not entry:
        return
    exec_line = entry.get("exec", desktop_id)
    for token in ("%f", "%F", "%u", "%U", "%i", "%c", "%k"):
        exec_line = exec_line.replace(token, "")
    subprocess.Popen(["sh", "-lc", exec_line.strip() or desktop_id], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def shutil_which(command):
    for directory in os.environ.get("PATH", "").split(os.pathsep):
        candidate = Path(directory) / command
        if candidate.exists() and os.access(candidate, os.X_OK):
            return str(candidate)
    return None


def trigger_action(action_id):
    actions = {
        "resume": [
            ["gtk-launch", "firefox.desktop"],
            ["gtk-launch", "org.gnome.Terminal.desktop"],
            ["gtk-launch", "nemo.desktop"],
        ],
        "terminal": [["gtk-launch", "org.gnome.Terminal.desktop"]],
        "gaming": [["/usr/local/bin/nextstep-gaming-mode", "toggle"]],
        "windows": [["/usr/local/bin/nextstep-windows-apps"]],
        "updates": [["/usr/local/bin/glassos-open-app-center"]],
        "cleanup": [["gtk-launch", "org.gnome.baobab.desktop"]],
    }
    for command in actions.get(action_id, []):
        subprocess.Popen(command, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def rofi_show():
    command = [
        "rofi",
        "-show",
        "glassos",
        "-modi",
        f"glassos:{os.path.realpath(__file__)}",
        "-show-icons",
        "-theme",
        THEME,
    ]
    subprocess.run(command, check=False)


def main():
    if "--show" in sys.argv:
        rofi_show()
        return 0

    info = os.environ.get("ROFI_INFO", "")
    if not info:
        show()
        return 0

    if info.startswith("desktop:"):
        launch_desktop(info.split(":", 1)[1])
        return 0
    if info.startswith("action:"):
        trigger_action(info.split(":", 1)[1])
        return 0
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
