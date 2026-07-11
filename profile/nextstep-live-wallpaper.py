#!/usr/bin/env python3
import argparse
import fcntl
import os
import signal
import subprocess
import sys
from pathlib import Path

import gi

gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
gi.require_version("GdkX11", "3.0")
from gi.repository import Gdk, GdkX11, GLib, Gtk


PRESETS = {
    "aurora": {
        "name": "Aurora Orbit",
        "path": "/usr/share/nextstep/live-wallpapers/nasa-aurora.webm",
        "fallback": "/usr/share/backgrounds/nextstep/nextstep-glass-desktop.svg",
        "subtitle": "Slow space glow for a calm desktop.",
    },
    "grace": {
        "name": "Earth Signals",
        "path": "/usr/share/nextstep/live-wallpapers/nasa-grace-water.webm",
        "fallback": "/usr/share/backgrounds/nextstep/nextstep-light-desktop.svg",
        "subtitle": "Scientific Earth motion with low visual noise.",
    },
    "amazon": {
        "name": "Amazon Flow",
        "path": "/usr/share/nextstep/live-wallpapers/nasa-amazon.mp4",
        "fallback": "/usr/share/backgrounds/nextstep/nextstep-night-desktop.svg",
        "subtitle": "A soft visualization loop for focus sessions.",
    },
}

CONFIG_DIR = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config")) / "nextstep"
RUNTIME_DIR = Path(os.environ.get("XDG_RUNTIME_DIR", f"/tmp/nextstep-{os.getuid()}"))
CONFIG_FILE = CONFIG_DIR / "live-wallpaper"
LOCK_FILE = RUNTIME_DIR / "live-wallpaper.lock"
DEFAULT_PRESET = "aurora"


def command_exists(command):
    for item in os.environ.get("PATH", "").split(os.pathsep):
        if item and os.access(Path(item) / command, os.X_OK):
            return True
    return False


def selected_preset():
    try:
        value = CONFIG_FILE.read_text(encoding="utf-8").strip()
    except FileNotFoundError:
        return DEFAULT_PRESET
    return value if value in PRESETS else DEFAULT_PRESET


def save_preset(preset):
    CONFIG_DIR.mkdir(parents=True, exist_ok=True)
    CONFIG_FILE.write_text(f"{preset}\n", encoding="utf-8")


def stop_running_instances():
    patterns = [
        "nextstep-live-wallpaper.*--run",
        "mpv.*live-wallpapers",
        "swww-daemon",
        "hyprpaper",
    ]
    for pattern in patterns:
        subprocess.run(
            ["pkill", "-u", str(os.getuid()), "-f", pattern],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            check=False,
        )


class LiveWallpaper:
    def __init__(self, preset):
        self.preset = PRESETS[preset]
        self.process = None
        self.window = Gtk.Window()
        self.window.set_title("NextStep Live Wallpaper")
        self.window.set_decorated(False)
        self.window.set_skip_taskbar_hint(True)
        self.window.set_skip_pager_hint(True)
        self.window.set_keep_below(True)
        self.window.stick()
        self.window.set_type_hint(Gdk.WindowTypeHint.DESKTOP)
        self.window.connect("realize", self.on_realize)
        self.window.connect("destroy", self.on_destroy)
        self.window.fullscreen()

    def run(self):
        self.window.show_all()
        Gtk.main()

    def on_realize(self, _window):
        media_path = self.preset["path"]
        if not Path(media_path).is_file() or not command_exists("mpv"):
            GLib.timeout_add_seconds(1, Gtk.main_quit)
            return

        xid = self.window.get_window().get_xid()
        command = [
            "mpv",
            f"--wid={xid}",
            "--no-audio",
            "--loop-file=inf",
            "--really-quiet",
            "--no-input-default-bindings",
            "--no-osc",
            "--profile=fast",
            "--panscan=1.0",
            "--video-sync=display-resample",
            media_path,
        ]
        self.process = subprocess.Popen(command)
        GLib.child_watch_add(self.process.pid, self.on_child_exit)

    def on_child_exit(self, _pid, _status):
        self.process = None
        Gtk.main_quit()

    def on_destroy(self, _window):
        if self.process and self.process.poll() is None:
            self.process.terminate()
            try:
                self.process.wait(timeout=2)
            except subprocess.TimeoutExpired:
                self.process.kill()


class Picker(Gtk.Window):
    def __init__(self):
        super().__init__(title="Live Wallpaper")
        self.set_default_size(440, 320)
        self.set_border_width(18)
        self.set_position(Gtk.WindowPosition.CENTER)

        outer = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=14)
        self.add(outer)

        title = Gtk.Label(label="<b>Choose Live Wallpaper</b>", xalign=0)
        title.set_use_markup(True)
        outer.pack_start(title, False, False, 0)

        self.listbox = Gtk.ListBox()
        self.listbox.set_selection_mode(Gtk.SelectionMode.SINGLE)
        outer.pack_start(self.listbox, True, True, 0)

        current = selected_preset()
        for key, preset in PRESETS.items():
            row = Gtk.ListBoxRow()
            row.key = key
            box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=3)
            box.set_border_width(10)
            name = Gtk.Label(label=f"<b>{preset['name']}</b>", xalign=0)
            name.set_use_markup(True)
            sub = Gtk.Label(label=preset["subtitle"], xalign=0)
            sub.get_style_context().add_class("dim-label")
            box.pack_start(name, False, False, 0)
            box.pack_start(sub, False, False, 0)
            row.add(box)
            self.listbox.add(row)
            if key == current:
                self.listbox.select_row(row)

        buttons = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        buttons.set_halign(Gtk.Align.END)
        outer.pack_start(buttons, False, False, 0)

        stop = Gtk.Button(label="Stop Motion")
        stop.connect("clicked", self.stop_motion)
        buttons.pack_start(stop, False, False, 0)

        apply = Gtk.Button(label="Apply")
        apply.get_style_context().add_class("suggested-action")
        apply.connect("clicked", self.apply_selection)
        buttons.pack_start(apply, False, False, 0)

    def apply_selection(self, _button):
        row = self.listbox.get_selected_row()
        if row is None:
            return
        save_preset(row.key)
        stop_running_instances()
        subprocess.Popen([sys.argv[0], "--run"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        self.destroy()

    def stop_motion(self, _button):
        stop_running_instances()
        self.destroy()


def run_wallpaper():
    if os.environ.get("XDG_SESSION_TYPE", "").lower() == "wayland":
        preset = PRESETS[selected_preset()]
        fallback = preset["fallback"]
        if command_exists("swww") and command_exists("swww-daemon") and Path(fallback).is_file():
            subprocess.Popen(["swww-daemon"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            subprocess.run(["swww", "query"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)
            subprocess.run(["swww", "img", fallback], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)
            return 0
        if command_exists("hyprpaper") and Path(fallback).is_file():
            RUNTIME_DIR.mkdir(parents=True, exist_ok=True)
            config = RUNTIME_DIR / "hyprpaper.conf"
            config.write_text(
                "preload = {0}\nwallpaper = ,{0}\nsplash = false\n".format(fallback),
                encoding="utf-8",
            )
            subprocess.Popen(["hyprpaper", "-c", str(config)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return 0

    RUNTIME_DIR.mkdir(parents=True, exist_ok=True)
    lock = open(LOCK_FILE, "w", encoding="utf-8")
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        return 0

    LiveWallpaper(selected_preset()).run()
    return 0


def main():
    parser = argparse.ArgumentParser(description="NextStep live wallpaper")
    parser.add_argument("--run", action="store_true")
    parser.add_argument("--picker", action="store_true")
    parser.add_argument("--set", choices=sorted(PRESETS))
    parser.add_argument("--stop", action="store_true")
    args = parser.parse_args()

    if args.stop:
        stop_running_instances()
        return 0
    if args.set:
        save_preset(args.set)
        stop_running_instances()
        subprocess.Popen([sys.argv[0], "--run"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return 0
    if args.picker:
        window = Picker()
        window.connect("destroy", Gtk.main_quit)
        window.show_all()
        Gtk.main()
        return 0
    return run_wallpaper()


if __name__ == "__main__":
    signal.signal(signal.SIGTERM, lambda *_args: Gtk.main_quit())
    raise SystemExit(main())
