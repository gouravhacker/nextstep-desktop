#!/usr/bin/env python3
import sys
from importlib.machinery import SourceFileLoader

import gi

gi.require_version("Gtk", "3.0")
from gi.repository import GLib, Gtk


def preview_button(icon_name, _size):
    labels = {
        "document-new-symbolic": "+",
        "view-refresh-symbolic": "Refresh",
        "media-playback-stop-symbolic": "Stop",
        "mail-send-symbolic": "Send",
    }
    return Gtk.Button(label=labels.get(icon_name, ""))


Gtk.Window.set_icon_name = lambda *_args: None
Gtk.HeaderBar.set_show_close_button = lambda *_args: None
Gtk.Image.new_from_icon_name = staticmethod(lambda *_args: Gtk.Image())
Gtk.Button.new_from_icon_name = staticmethod(preview_button)

target = sys.argv[1]
module = SourceFileLoader("nextstep_preview_target", target).load_module()
application_class = getattr(module, sys.argv[2])
if len(sys.argv) > 3 and sys.argv[3] == "cloud":
    original_init = module.LocalAIWindow.__init__

    def preview_cloud_init(self, app):
        original_init(self, app)
        GLib.idle_add(self.mode_combo.set_active_id, "cloud")

    module.LocalAIWindow.__init__ = preview_cloud_init
application_class().run(None)
