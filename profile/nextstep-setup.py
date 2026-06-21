#!/usr/bin/env python3
import json
import os
import re
import subprocess
import tempfile

import gi

gi.require_version("Gtk", "3.0")
from gi.repository import GdkPixbuf, GLib, Gtk


class Setup(Gtk.ApplicationWindow):
    def __init__(self, app):
        super().__init__(application=app, title="Install NextStep Desktop")
        self.set_default_size(1080, 680)
        self.set_position(Gtk.WindowPosition.CENTER)
        self.set_icon_name("system-software-install")
        self.config_path = None
        self.progress_path = None
        self.process = None
        self.is_uefi = os.path.isdir("/sys/firmware/efi")

        css = Gtk.CssProvider()
        css.load_from_data(
            b"""
            window {
                background: #f0f0f0;
                color: #1d1d1f;
                font-family: 'Inter', 'Helvetica Neue', 'Noto Sans', sans-serif;
            }
            .sidebar {
                background: rgba(255, 255, 255, 0.72);
                color: #1d1d1f;
                padding: 28px 20px;
                border-right: 1px solid rgba(0, 0, 0, 0.12);
            }
            .content { padding: 36px 40px; }
            .title { font-size: 26px; font-weight: 600; color: #1d1d1f; letter-spacing: -0.3px; }
            .sidebar-title { font-size: 20px; font-weight: 600; color: #1d1d1f; }
            .sidebar-subtitle { color: #86868b; font-size: 12px; }
            .step { font-size: 13px; color: #86868b; padding: 6px 0; }
            .active-step { color: #007AFF; font-weight: 600; }
            .completed-step { color: #34C759; }
            .hero-card {
                background: linear-gradient(135deg, #667eea 0%, #764ba2 50%, #f093fb 100%);
                border-radius: 20px;
                padding: 32px;
                box-shadow: 0 8px 32px rgba(102, 126, 234, 0.25);
            }
            .hero-title { font-size: 32px; font-weight: 700; color: #ffffff; letter-spacing: -0.5px; }
            .hero-subtitle { font-size: 14px; color: rgba(255, 255, 255, 0.85); }
            .pill {
                background: rgba(255, 255, 255, 0.22);
                color: #ffffff;
                border-radius: 999px;
                padding: 4px 12px;
                font-size: 11px;
                font-weight: 600;
            }
            .feature-card {
                background: #ffffff;
                border: 1px solid rgba(0, 0, 0, 0.06);
                border-radius: 16px;
                padding: 18px;
                box-shadow: 0 2px 12px rgba(0, 0, 0, 0.06);
            }
            .feature-title { font-size: 14px; font-weight: 600; color: #1d1d1f; }
            .muted { color: #86868b; font-size: 13px; }
            .notice {
                background: #ffffff;
                border: 1px solid rgba(0, 0, 0, 0.08);
                border-left: 3px solid #007AFF;
                border-radius: 12px;
                padding: 14px;
                color: #636366;
                font-size: 13px;
            }
            .warning-notice {
                background: #ffffff;
                border: 1px solid rgba(0, 0, 0, 0.08);
                border-left: 3px solid #FF9500;
                border-radius: 12px;
                padding: 14px;
                color: #636366;
                font-size: 13px;
            }
            button.suggested-action {
                background: #007AFF;
                color: white;
                border-radius: 20px;
                padding: 8px 24px;
                font-weight: 600;
                font-size: 14px;
                border: none;
                box-shadow: 0 2px 8px rgba(0, 122, 255, 0.3);
            }
            button.suggested-action:hover {
                background: #0063d1;
            }
            button {
                border-radius: 20px;
                padding: 7px 16px;
                font-size: 13px;
                background: #e5e5ea;
                border: none;
                color: #1d1d1f;
            }
            button:hover {
                background: #d1d1d6;
            }
            button.destructive-action {
                background: #FF3B30;
                color: white;
                border: none;
            }
            button.text-button, button.flat {
                background: transparent;
                color: #007AFF;
                font-weight: 500;
                box-shadow: none;
            }
            entry {
                background: #ffffff;
                color: #1d1d1f;
                border-radius: 10px;
                border: 1px solid rgba(0, 0, 0, 0.12);
                padding: 8px 12px;
            }
            entry:focus {
                border-color: #007AFF;
                box-shadow: 0 0 0 3px rgba(0, 122, 255, 0.15);
            }
            combobox {
                background: #ffffff;
                color: #1d1d1f;
                border-radius: 10px;
            }
            treeview {
                background: #ffffff;
                color: #1d1d1f;
                border-radius: 10px;
            }
            treeview:selected {
                background: #007AFF;
                color: white;
            }
            progressbar trough {
                background: #e5e5ea;
                border-radius: 4px;
                min-height: 6px;
            }
            progressbar progress {
                background: #007AFF;
                border-radius: 4px;
                min-height: 6px;
            }
            checkbutton check {
                border-radius: 4px;
            }
            checkbutton check:checked {
                background: #007AFF;
            }
            radiobutton radio:checked {
                background: #007AFF;
            }
            scale trough {
                background: #e5e5ea;
                border-radius: 4px;
                min-height: 6px;
            }
            scale highlight {
                background: #007AFF;
                border-radius: 4px;
            }
            scale slider {
                background: #ffffff;
                border-radius: 50%;
                box-shadow: 0 1px 4px rgba(0, 0, 0, 0.2);
                min-width: 20px;
                min-height: 20px;
            }
            .partition-bar {
                border-radius: 8px;
                min-height: 28px;
            }
            .partition-windows { background: #007AFF; border-radius: 8px 0 0 8px; min-height: 28px; }
            .partition-nextstep { background: #34C759; border-radius: 0 8px 8px 0; min-height: 28px; }
        """
        )
        Gtk.StyleContext.add_provider_for_screen(
            self.get_screen(), css, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
        )

        outer = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL)
        self.add(outer)
        sidebar = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
        sidebar.get_style_context().add_class("sidebar")
        sidebar.set_size_request(240, -1)
        outer.pack_start(sidebar, False, False, 0)

        brand = Gtk.Label(label="NextStep", xalign=0)
        brand.get_style_context().add_class("sidebar-title")
        sidebar.pack_start(brand, False, False, 0)
        subtitle = Gtk.Label(label="Desktop Setup Assistant", xalign=0)
        subtitle.get_style_context().add_class("sidebar-subtitle")
        subtitle.set_margin_bottom(28)
        sidebar.pack_start(subtitle, False, False, 0)
        self.step_labels = []
        step_names = (
            "Welcome",
            "Install location",
            "Your account",
            "Ready",
            "Installing",
        )
        for index, text in enumerate(step_names):
            row = Gtk.Box(spacing=10)
            badge = Gtk.Label(label=str(index + 1))
            badge.set_size_request(24, 24)
            badge.get_style_context().add_class("step")
            row.pack_start(badge, False, False, 0)
            label = Gtk.Label(label=text, xalign=0)
            label.get_style_context().add_class("step")
            row.pack_start(label, False, False, 0)
            sidebar.pack_start(row, False, False, 0)
            self.step_labels.append(label)
        sidebar.pack_end(Gtk.Label(label="NextStep 2026", xalign=0), False, False, 0)

        right = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        right.get_style_context().add_class("content")
        outer.pack_start(right, True, True, 0)
        self.stack = Gtk.Stack(transition_type=Gtk.StackTransitionType.SLIDE_LEFT_RIGHT)
        right.pack_start(self.stack, True, True, 0)
        self.pages = [
            self.welcome_page(),
            self.disk_page(),
            self.account_page(),
            self.summary_page(),
            self.progress_page(),
        ]
        for index, page in enumerate(self.pages):
            self.stack.add_named(page, str(index))

        nav = Gtk.Box(spacing=12)
        nav.set_margin_top(12)
        right.pack_end(nav, False, False, 0)
        self.back = Gtk.Button(label="Go Back")
        self.back.get_style_context().add_class("flat")
        self.back.connect("clicked", lambda *_: self.go(-1))
        nav.pack_start(self.back, False, False, 0)
        nav.pack_end(Gtk.Box(), True, True, 0)
        self.next = Gtk.Button(label="Continue")
        self.next.get_style_context().add_class("suggested-action")
        self.next_handler = self.next.connect("clicked", lambda *_: self.go(1))
        nav.pack_end(self.next, False, False, 0)
        self.page = 0
        self.show_page(0)

    def heading(self, title, text):
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=14)
        label = Gtk.Label(label=title, xalign=0)
        label.get_style_context().add_class("title")
        box.pack_start(label, False, False, 0)
        detail = Gtk.Label(label=text, xalign=0)
        detail.set_line_wrap(True)
        box.pack_start(detail, False, False, 0)
        return box

    def feature_card(self, title, text):
        card = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
        card.get_style_context().add_class("feature-card")
        card.set_hexpand(True)
        title_label = Gtk.Label(label=title, xalign=0)
        title_label.get_style_context().add_class("feature-title")
        card.pack_start(title_label, False, False, 0)
        detail = Gtk.Label(label=text, xalign=0)
        detail.set_line_wrap(True)
        detail.get_style_context().add_class("muted")
        card.pack_start(detail, True, True, 0)
        return card

    def welcome_page(self):
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=16)
        hero = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=14)
        hero.get_style_context().add_class("hero-card")
        hero.set_margin_bottom(8)

        pill = Gtk.Label(label="SETUP ASSISTANT", xalign=0)
        pill.get_style_context().add_class("pill")
        pill.set_halign(Gtk.Align.START)
        hero.pack_start(pill, False, False, 0)

        title = Gtk.Label(label="Welcome to NextStep", xalign=0)
        title.get_style_context().add_class("hero-title")
        hero.pack_start(title, False, False, 0)

        subtitle = Gtk.Label(
            label=(
                "A modern desktop experience with security, performance, "
                "and compatibility built in. This assistant will guide you "
                "through installation in just a few steps."
            ),
            xalign=0,
        )
        subtitle.set_line_wrap(True)
        subtitle.get_style_context().add_class("hero-subtitle")
        hero.pack_start(subtitle, False, False, 0)
        box.pack_start(hero, False, False, 0)

        grid = Gtk.Grid()
        grid.set_column_spacing(12)
        grid.set_row_spacing(12)
        grid.attach(
            self.feature_card(
                "\u2728 Guided Setup",
                "The installer opens automatically. Choose your disk, "
                "create an account, and you\u2019re ready.",
            ),
            0, 0, 1, 1,
        )
        grid.attach(
            self.feature_card(
                "\U0001F3AE Work & Play",
                "Firefox, office suite, Steam, Wine, GameMode, Vulkan, "
                "and Android app support included.",
            ),
            1, 0, 1, 1,
        )
        grid.attach(
            self.feature_card(
                "\U0001F512 Secure by Default",
                "Full-disk encryption, firewall, AppArmor, Secure Boot, "
                "and rollback snapshots.",
            ),
            0, 1, 1, 1,
        )
        grid.attach(
            self.feature_card(
                "\U0001F4BB Dual Boot Ready",
                "Install alongside Windows automatically\u2014no manual "
                "partitioning required.",
            ),
            1, 1, 1, 1,
        )
        box.pack_start(grid, True, True, 0)

        notice = Gtk.Label(
            label=(
                "Internet is optional. The installer uses online packages "
                "when available, or installs from the USB drive."
            ),
            xalign=0,
        )
        notice.set_line_wrap(True)
        notice.get_style_context().add_class("notice")
        box.pack_end(notice, False, False, 0)
        return box

    def disk_page(self):
        box = self.heading(
            "Choose where to install",
            "Select how NextStep should be installed on this computer.",
        )

        mode_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        mode_box.set_margin_top(14)
        box.pack_start(mode_box, False, False, 0)
        self.erase_mode = Gtk.RadioButton.new_with_label_from_widget(
            None, "Erase entire disk \u2014 use the full disk for NextStep"
        )
        self.auto_dual_mode = Gtk.RadioButton.new_with_label_from_widget(
            self.erase_mode, "Install alongside Windows \u2014 automatically shrink and partition"
        )
        self.manual_mode = Gtk.RadioButton.new_with_label_from_widget(
            self.erase_mode, "Advanced \u2014 choose an existing partition manually"
        )
        self.erase_mode.set_active(True)
        self.erase_mode.connect("toggled", self.on_install_mode_changed)
        self.auto_dual_mode.connect("toggled", self.on_install_mode_changed)
        self.manual_mode.connect("toggled", self.on_install_mode_changed)
        mode_box.pack_start(self.erase_mode, False, False, 0)
        mode_box.pack_start(self.auto_dual_mode, False, False, 0)
        mode_box.pack_start(self.manual_mode, False, False, 0)

        self.location_stack = Gtk.Stack(
            transition_type=Gtk.StackTransitionType.CROSSFADE
        )
        box.pack_start(self.location_stack, True, True, 10)

        # --- Erase mode page ---
        erase_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        self.disk_store = Gtk.ListStore(str, str, str)
        self.disk = Gtk.TreeView(model=self.disk_store)
        for index, title in enumerate(("Disk", "Model", "Size")):
            self.disk.append_column(
                Gtk.TreeViewColumn(title, Gtk.CellRendererText(), text=index)
            )
        self.disk.get_selection().set_mode(Gtk.SelectionMode.SINGLE)
        erase_box.pack_start(self.disk, True, True, 0)
        erase_warning = Gtk.Label(
            label="\u26A0 Everything on the selected disk will be permanently erased.",
            xalign=0,
        )
        erase_warning.set_line_wrap(True)
        erase_warning.get_style_context().add_class("warning-notice")
        erase_box.pack_start(erase_warning, False, False, 0)
        self.location_stack.add_named(erase_box, "erase")

        # --- Auto dual boot page ---
        auto_dual_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10)
        self.windows_info = Gtk.Label(
            label="Scanning for Windows partitions...", xalign=0
        )
        self.windows_info.set_line_wrap(True)
        auto_dual_box.pack_start(self.windows_info, False, False, 0)

        self.windows_store = Gtk.ListStore(str, str, str, str)
        self.windows_partition_list = Gtk.TreeView(model=self.windows_store)
        for index, title in enumerate(("Partition", "Label", "Size", "Free")):
            self.windows_partition_list.append_column(
                Gtk.TreeViewColumn(title, Gtk.CellRendererText(), text=index)
            )
        self.windows_partition_list.get_selection().set_mode(Gtk.SelectionMode.SINGLE)
        self.windows_partition_list.get_selection().connect(
            "changed", self.on_windows_partition_selected
        )
        auto_dual_box.pack_start(self.windows_partition_list, False, False, 0)

        slider_label = Gtk.Label(label="Space for NextStep:", xalign=0)
        slider_label.set_margin_top(8)
        auto_dual_box.pack_start(slider_label, False, False, 0)

        self.size_slider = Gtk.Scale.new_with_range(
            Gtk.Orientation.HORIZONTAL, 40, 200, 5
        )
        self.size_slider.set_value(60)
        self.size_slider.set_draw_value(False)
        self.size_slider.connect("value-changed", self.on_size_slider_changed)
        auto_dual_box.pack_start(self.size_slider, False, False, 0)

        self.size_label = Gtk.Label(label="NextStep: 60 GB", xalign=0.5)
        self.size_label.get_style_context().add_class("muted")
        auto_dual_box.pack_start(self.size_label, False, False, 0)

        bar_frame = Gtk.Box(spacing=0)
        bar_frame.set_margin_top(4)
        self.win_bar = Gtk.DrawingArea()
        self.win_bar.get_style_context().add_class("partition-windows")
        self.win_bar.set_size_request(300, 28)
        bar_frame.pack_start(self.win_bar, True, True, 0)
        self.ns_bar = Gtk.DrawingArea()
        self.ns_bar.get_style_context().add_class("partition-nextstep")
        self.ns_bar.set_size_request(100, 28)
        bar_frame.pack_start(self.ns_bar, False, False, 0)
        auto_dual_box.pack_start(bar_frame, False, False, 0)

        bar_labels = Gtk.Box()
        self.win_bar_label = Gtk.Label(label="Windows", xalign=0)
        self.win_bar_label.get_style_context().add_class("muted")
        bar_labels.pack_start(self.win_bar_label, True, True, 0)
        self.ns_bar_label = Gtk.Label(label="NextStep", xalign=1)
        self.ns_bar_label.get_style_context().add_class("muted")
        bar_labels.pack_end(self.ns_bar_label, False, False, 0)
        auto_dual_box.pack_start(bar_labels, False, False, 0)

        auto_dual_warning = Gtk.Label(
            label=(
                "\u26A0 Windows will be resized. Back up your important files first. "
                "The installer will shrink the Windows partition, create a new partition "
                "for NextStep, and set up a startup menu to choose between them."
            ),
            xalign=0,
        )
        auto_dual_warning.set_line_wrap(True)
        auto_dual_warning.get_style_context().add_class("warning-notice")
        auto_dual_box.pack_start(auto_dual_warning, False, False, 4)
        self.location_stack.add_named(auto_dual_box, "auto_dual")

        # --- Manual mode page ---
        manual_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10)
        manual_header = Gtk.Box(spacing=8)
        manual_header.pack_start(
            Gtk.Label(
                label=(
                    "Select only the empty partition prepared for NextStep. "
                    "Windows and data partitions must not be selected."
                ),
                xalign=0,
            ),
            True, True, 0,
        )
        partition_editor = Gtk.Button(label="Partition Editor")
        partition_editor.connect("clicked", self.open_partition_editor)
        manual_header.pack_end(partition_editor, False, False, 0)
        refresh = Gtk.Button(label="Refresh")
        refresh.connect("clicked", lambda *_: self.refresh_storage())
        manual_header.pack_end(refresh, False, False, 0)
        manual_box.pack_start(manual_header, False, False, 0)

        self.partition_store = Gtk.ListStore(str, str, str, str, str)
        self.partition = Gtk.TreeView(model=self.partition_store)
        for index, title in enumerate(
            ("Partition", "Disk", "Size", "File system", "Label")
        ):
            self.partition.append_column(
                Gtk.TreeViewColumn(title, Gtk.CellRendererText(), text=index)
            )
        self.partition.get_selection().set_mode(Gtk.SelectionMode.SINGLE)
        manual_box.pack_start(self.partition, True, True, 0)

        self.efi_row = Gtk.Box(spacing=12)
        self.efi_row.pack_start(
            Gtk.Label(label="EFI System Partition", xalign=0), False, False, 0
        )
        self.efi_store = Gtk.ListStore(str, str)
        self.efi_partition = Gtk.ComboBox.new_with_model(self.efi_store)
        renderer = Gtk.CellRendererText()
        self.efi_partition.pack_start(renderer, True)
        self.efi_partition.add_attribute(renderer, "text", 1)
        self.efi_row.pack_start(self.efi_partition, True, True, 0)
        if not self.is_uefi:
            self.efi_row.set_no_show_all(True)
            self.efi_row.hide()
        manual_box.pack_start(self.efi_row, False, False, 0)

        manual_note = Gtk.Label(
            label=(
                "Only the selected NextStep root partition is formatted. "
                "The EFI partition is reused to preserve Windows Boot Manager."
            ) if self.is_uefi else (
                "Only the selected root partition is formatted. "
                "BIOS/GPT installations require an existing BIOS boot partition."
            ),
            xalign=0,
        )
        manual_note.set_line_wrap(True)
        manual_note.get_style_context().add_class("notice")
        manual_box.pack_start(manual_note, False, False, 0)
        self.location_stack.add_named(manual_box, "manual")
        self.location_stack.set_visible_child_name("erase")

        # --- Options below the mode stack ---
        self.encrypt = Gtk.CheckButton(
            label="Encrypt my files with a separate disk password"
        )
        self.encrypt.set_active(True)
        box.pack_start(self.encrypt, False, False, 2)
        self.secure_boot = Gtk.CheckButton(
            label="Prepare owner-controlled Secure Boot keys"
        )
        self.secure_boot.set_active(self.is_uefi)
        self.secure_boot.set_sensitive(self.is_uefi)
        self.secure_boot.set_tooltip_text(
            "Boot files are signed during installation. Keys are enrolled "
            "automatically only when firmware is in Setup Mode."
        )
        box.pack_start(self.secure_boot, False, False, 2)

        source_row = Gtk.Box(spacing=12)
        source_row.set_margin_top(6)
        source_row.pack_start(
            Gtk.Label(label="Installer source", xalign=0), False, False, 0
        )
        self.install_source = Gtk.ComboBoxText()
        self.install_source.append(
            "auto", "Automatic \u2014 online if available, offline from USB if not"
        )
        self.install_source.append("offline", "Offline from USB \u2014 fastest, no internet")
        self.install_source.append("online", "Online repositories \u2014 latest packages")
        self.install_source.set_active_id("auto")
        source_row.pack_start(self.install_source, True, True, 0)
        box.pack_start(source_row, False, False, 2)

        self.refresh_storage()
        return box

    @staticmethod
    def human_size(value):
        try:
            return f"{int(value) / 1024**3:.1f} GB"
        except (TypeError, ValueError):
            return "Unknown"

    @staticmethod
    def flatten_devices(devices):
        result = []
        for device in devices:
            result.append(device)
            result.extend(Setup.flatten_devices(device.get("children") or []))
        return result

    def refresh_storage(self):
        try:
            raw = subprocess.check_output(
                [
                    "lsblk",
                    "-J",
                    "-p",
                    "-b",
                    "-o",
                    "PATH,SIZE,MODEL,TYPE,RM,PKNAME,FSTYPE,LABEL,PARTTYPE,MOUNTPOINTS",
                ],
                text=True,
            )
            devices = json.loads(raw).get("blockdevices", [])
            live_source = subprocess.run(
                ["findmnt", "-nro", "SOURCE", "/run/archiso/bootmnt"],
                check=False,
                capture_output=True,
                text=True,
            ).stdout.strip()
        except Exception as exc:
            self.error(f"Could not read storage devices: {exc}")
            return

        flat_devices = self.flatten_devices(devices)
        by_path = {item.get("path"): item for item in flat_devices}
        live_item = by_path.get(live_source, {})
        live_parent = live_item.get("pkname") or live_source

        self.disk_store.clear()
        self.partition_store.clear()
        self.efi_store.clear()
        for item in flat_devices:
            path = item.get("path") or ""
            virtual_disk = re.match(r"^/dev/(zram|loop|ram|sr|fd)", path)
            item_size = int(item.get("size") or 0)
            if (
                item.get("type") == "disk"
                and not virtual_disk
                and path != live_parent
                and item_size >= 32 * 1024**3
            ):
                self.disk_store.append(
                    [
                        path,
                        (item.get("model") or "Unknown disk").strip(),
                        self.human_size(item.get("size")),
                    ]
                )
            if item.get("type") != "part":
                continue
            parent = item.get("pkname") or ""
            if path == live_source or parent == live_parent:
                continue
            fstype = item.get("fstype") or ""
            label = item.get("label") or ""
            size = self.human_size(item.get("size"))
            parttype = (item.get("parttype") or "").lower()
            is_efi = parttype in (
                "c12a7328-f81f-11d2-ba4b-00a0c93ec93b",
                "0xef",
                "ef",
            )
            if item_size >= 30 * 1024**3 and not is_efi:
                self.partition_store.append([path, parent, size, fstype, label])
            if is_efi and fstype.lower() in ("vfat", "fat", "fat32"):
                display = f"{path} - {size}"
                if label:
                    display += f" - {label}"
                self.efi_store.append([path, display])

        if len(self.disk_store):
            self.disk.get_selection().select_path(0)
        if len(self.partition_store):
            self.partition.get_selection().select_path(0)
        if len(self.efi_store):
            self.efi_partition.set_active(0)

    def on_install_mode_changed(self, *_):
        if hasattr(self, "location_stack"):
            if self.erase_mode.get_active():
                self.location_stack.set_visible_child_name("erase")
            elif self.auto_dual_mode.get_active():
                self.location_stack.set_visible_child_name("auto_dual")
                self.refresh_windows_partitions()
            else:
                self.location_stack.set_visible_child_name("manual")

    def refresh_windows_partitions(self):
        self.windows_store.clear()
        try:
            raw = subprocess.check_output(
                ["lsblk", "-J", "-p", "-b", "-o",
                 "PATH,SIZE,TYPE,FSTYPE,LABEL,MOUNTPOINTS"],
                text=True,
            )
            devices = json.loads(raw).get("blockdevices", [])
        except Exception as exc:
            self.windows_info.set_text(f"Could not scan partitions: {exc}")
            return
        flat = self.flatten_devices(devices)
        found = 0
        for item in flat:
            fstype = (item.get("fstype") or "").lower()
            if item.get("type") == "part" and fstype == "ntfs":
                path = item.get("path", "")
                label = item.get("label") or "Windows"
                size_bytes = int(item.get("size") or 0)
                size_gb = size_bytes / (1024 ** 3)
                # Estimate free space via ntfsinfo if available
                free_text = "unknown"
                try:
                    info = subprocess.check_output(
                        ["ntfsinfo", "-m", path],
                        text=True, stderr=subprocess.DEVNULL, timeout=10,
                    )
                    for line in info.splitlines():
                        if "free clusters" in line.lower():
                            parts = line.split(":")
                            if len(parts) >= 2:
                                clusters = int(parts[1].strip().split()[0])
                                # Assume 4096 byte clusters as default
                                free_gb = (clusters * 4096) / (1024 ** 3)
                                free_text = f"{free_gb:.0f} GB"
                except Exception:
                    free_text = "scan needed"
                if size_gb >= 60:
                    self.windows_store.append([
                        path, label, f"{size_gb:.0f} GB", free_text
                    ])
                    found += 1
        if found > 0:
            self.windows_info.set_text(
                f"Found {found} Windows partition(s). Select one to install alongside."
            )
            self.windows_partition_list.get_selection().select_path(0)
        else:
            self.windows_info.set_text(
                "No Windows NTFS partitions found. Use Erase or Advanced mode."
            )

    def on_windows_partition_selected(self, selection):
        model, iterator = selection.get_selected()
        if iterator is None:
            return
        size_text = model[iterator][2]
        try:
            total_gb = int(size_text.replace(" GB", ""))
        except (ValueError, AttributeError):
            total_gb = 200
        max_ns = max(40, total_gb - 40)
        self.size_slider.set_range(40, max_ns)
        self.size_slider.set_value(min(60, max_ns))
        self.on_size_slider_changed(self.size_slider)

    def on_size_slider_changed(self, scale):
        ns_gb = int(scale.get_value())
        self.size_label.set_text(f"NextStep: {ns_gb} GB")
        # Update the visual partition bar proportions
        model, iterator = self.windows_partition_list.get_selection().get_selected()
        if iterator:
            try:
                total_gb = int(model[iterator][2].replace(" GB", ""))
            except (ValueError, AttributeError):
                total_gb = 200
            win_gb = total_gb - ns_gb
            win_ratio = max(0.1, win_gb / total_gb)
            ns_ratio = max(0.1, ns_gb / total_gb)
            total_width = 400
            self.win_bar.set_size_request(int(total_width * win_ratio), 28)
            self.ns_bar.set_size_request(int(total_width * ns_ratio), 28)
            self.win_bar_label.set_text(f"Windows ({win_gb} GB)")
            self.ns_bar_label.set_text(f"NextStep ({ns_gb} GB)")

    def selected_windows_partition(self):
        model, iterator = self.windows_partition_list.get_selection().get_selected()
        return None if iterator is None else [model[iterator][i] for i in range(4)]

    def open_partition_editor(self, *_):
        try:
            subprocess.Popen(["sudo", "-n", "/usr/bin/gparted"])
        except Exception as exc:
            self.error(f"Could not open the partition editor: {exc}")

    def account_page(self):
        box = self.heading(
            "Create your account",
            "These details are used for your installed desktop.",
        )
        grid = Gtk.Grid(column_spacing=18, row_spacing=14)
        grid.set_margin_top(24)
        box.pack_start(grid, False, False, 0)
        fields = (
            ("Your name", "full_name", False),
            ("Username", "username", False),
            ("Computer name", "hostname", False),
            ("Password", "password", True),
            ("Confirm password", "confirm", True),
            ("Disk encryption password", "encryption_password", True),
            ("Confirm disk password", "encryption_confirm", True),
        )
        self.entries = {}
        for row, (label, key, secret) in enumerate(fields):
            grid.attach(Gtk.Label(label=label, xalign=0), 0, row, 1, 1)
            entry = Gtk.Entry()
            entry.set_visibility(not secret)
            entry.set_input_purpose(
                Gtk.InputPurpose.PASSWORD if secret else Gtk.InputPurpose.FREE_FORM
            )
            grid.attach(entry, 1, row, 1, 1)
            self.entries[key] = entry
        self.encrypt.connect("toggled", self.on_encrypt_changed)
        self.on_encrypt_changed()
        self.entries["hostname"].set_text("nextstep-pc")
        grid.attach(Gtk.Label(label="Time zone", xalign=0), 0, len(fields), 1, 1)
        self.timezone = Gtk.Entry(text="Asia/Kolkata")
        grid.attach(self.timezone, 1, len(fields), 1, 1)
        return box

    def on_encrypt_changed(self, *_):
        enabled = self.encrypt.get_active()
        for key in ("encryption_password", "encryption_confirm"):
            if key in self.entries:
                self.entries[key].set_sensitive(enabled)

    def summary_page(self):
        box = self.heading(
            "Ready to install",
            "Review the choices below. Nothing changes until you select Install.",
        )
        self.summary = Gtk.Label(xalign=0, yalign=0)
        self.summary.set_line_wrap(True)
        self.summary.set_selectable(True)
        box.pack_start(self.summary, True, True, 28)
        self.summary_warning = Gtk.Label(xalign=0)
        self.summary_warning.set_line_wrap(True)
        box.pack_end(self.summary_warning, False, False, 0)
        return box

    def progress_page(self):
        box = self.heading(
            "Installing NextStep Desktop",
            "Keep the computer powered on. You can restart when installation is complete.",
        )
        self.progress = Gtk.ProgressBar(show_text=True)
        self.progress.set_margin_top(60)
        box.pack_start(self.progress, False, False, 0)
        self.status = Gtk.Label(label="Preparing...", xalign=0)
        self.status.set_margin_top(18)
        self.status.set_line_wrap(True)
        box.pack_start(self.status, False, False, 0)
        return box

    def selected_disk(self):
        model, iterator = self.disk.get_selection().get_selected()
        return None if iterator is None else [model[iterator][i] for i in range(3)]

    def selected_root_partition(self):
        model, iterator = self.partition.get_selection().get_selected()
        return None if iterator is None else [model[iterator][i] for i in range(5)]

    def selected_efi_partition(self):
        iterator = self.efi_partition.get_active_iter()
        return None if iterator is None else self.efi_store[iterator][0]

    def validate_location(self):
        if self.erase_mode.get_active():
            if not self.selected_disk():
                return "Select the disk where NextStep Desktop should be installed."
            return None
        if self.auto_dual_mode.get_active():
            win_part = self.selected_windows_partition()
            if not win_part:
                return "Select the Windows partition to install alongside."
            ns_gb = int(self.size_slider.get_value())
            if ns_gb < 40:
                return "NextStep needs at least 40 GB of space."
            return None
        root = self.selected_root_partition()
        if not root:
            return "Select the partition to use for the NextStep system."
        if self.is_uefi and not self.selected_efi_partition():
            return "Select an existing EFI System Partition."
        if self.is_uefi and root[0] == self.selected_efi_partition():
            return "The root and EFI selections must be different partitions."
        return None

    def validate_account(self):
        username = self.entries["username"].get_text().strip()
        full_name = self.entries["full_name"].get_text().strip()
        hostname = self.entries["hostname"].get_text().strip()
        password = self.entries["password"].get_text()
        if not re.fullmatch(r"[a-z_][a-z0-9_-]{0,31}", username):
            return "Use a lowercase username containing letters, numbers, _ or -."
        if username == "root":
            return "The username root is reserved. Choose another username."
        if len(full_name) > 64 or any(char in full_name for char in ":\r\n"):
            return "Your name must be 64 characters or fewer and cannot contain a colon."
        if not re.fullmatch(
            r"[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?", hostname
        ):
            return "Enter a valid computer name."
        if len(password) < 8:
            return "Use a password containing at least 8 characters."
        if password != self.entries["confirm"].get_text():
            return "The passwords do not match."
        if self.encrypt.get_active():
            encryption_password = self.entries[
                "encryption_password"
            ].get_text()
            if len(encryption_password) < 12:
                return "Use a disk encryption password with at least 12 characters."
            if encryption_password == password:
                return "Use a disk encryption password different from your account password."
            if encryption_password != self.entries[
                "encryption_confirm"
            ].get_text():
                return "The disk encryption passwords do not match."
        return None

    def error(self, text):
        dialog = Gtk.MessageDialog(
            transient_for=self,
            flags=Gtk.DialogFlags.MODAL,
            message_type=Gtk.MessageType.ERROR,
            buttons=Gtk.ButtonsType.OK,
            text=text,
        )
        dialog.run()
        dialog.destroy()

    @staticmethod
    def install_log_tail():
        try:
            with open(
                "/run/nextstep-installer/install.log",
                encoding="utf-8",
                errors="replace",
            ) as stream:
                lines = [line.strip() for line in stream if line.strip()]
        except OSError:
            return ""
        return "\n".join(lines[-8:])[-1200:]

    def show_page(self, page):
        self.page = page
        self.stack.set_visible_child_name(str(page))
        for index, label in enumerate(self.step_labels):
            label.get_style_context().remove_class("active-step")
            label.get_style_context().remove_class("completed-step")
            if index == page:
                label.get_style_context().add_class("active-step")
            elif index < page:
                label.get_style_context().add_class("completed-step")
        self.back.set_visible(page not in (0, 4))
        self.next.set_visible(page != 4)
        if page == 0:
            self.next.set_label("Get Started")
        elif page == 3:
            self.next.set_label("Install NextStep")
        else:
            self.next.set_label("Continue")

    def go(self, direction):
        if direction < 0:
            self.show_page(max(0, self.page - 1))
            return
        if self.page == 1:
            message = self.validate_location()
            if message:
                self.error(message)
                return
        if self.page == 2:
            message = self.validate_account()
            if message:
                self.error(message)
                return
            if self.erase_mode.get_active():
                disk = self.selected_disk()
                location = (
                    "<b>Installation mode</b>\nErase entire disk\n\n"
                    f"<b>Disk</b>\n{disk[0]} \u2014 "
                    f"{GLib.markup_escape_text(disk[1])} ({disk[2]})"
                )
                self.summary_warning.set_text(
                    "\u26A0 All partitions and files on the selected disk will be "
                    "permanently erased."
                )
            elif self.auto_dual_mode.get_active():
                win_part = self.selected_windows_partition()
                ns_gb = int(self.size_slider.get_value())
                location = (
                    "<b>Installation mode</b>\nInstall alongside Windows (automatic)\n\n"
                    f"<b>Windows partition</b>\n{win_part[0]} \u2014 "
                    f"{GLib.markup_escape_text(win_part[1])} ({win_part[2]})\n\n"
                    f"<b>NextStep space</b>\n{ns_gb} GB (carved from Windows partition)"
                )
                self.summary_warning.set_text(
                    "\u26A0 The Windows partition will be shrunk and a new partition "
                    "created for NextStep. Windows files are preserved but you should "
                    "have a backup. A startup menu will let you choose between them."
                )
            else:
                root = self.selected_root_partition()
                efi = self.selected_efi_partition()
                location = (
                    "<b>Installation mode</b>\nAdvanced (manual partition)\n\n"
                    f"<b>Root partition (formatted)</b>\n{root[0]} \u2014 {root[2]}"
                )
                if self.is_uefi:
                    location += f"\n\n<b>EFI partition (preserved)</b>\n{efi}"
                self.summary_warning.set_text(
                    "\u26A0 The selected root partition will be permanently erased. "
                    "Windows and the EFI partition are preserved. "
                    "A startup menu will let you choose between them."
                )
            self.summary.set_markup(
                f"{location}\n\n"
                f"<b>Account</b>\n"
                f"{GLib.markup_escape_text(self.entries['full_name'].get_text())} "
                f"({self.entries['username'].get_text()})\n\n"
                f"<b>Computer</b>\n{self.entries['hostname'].get_text()}\n\n"
                f"<b>Encryption</b>\n"
                f"{'Enabled' if self.encrypt.get_active() else 'Disabled'}\n\n"
                f"<b>Secure Boot</b>\n"
                f"{'Enabled' if self.secure_boot.get_active() else 'Disabled'}\n\n"
                f"<b>Source</b>\n"
                f"{GLib.markup_escape_text(self.install_source.get_active_text() or 'Automatic')}"
            )
        if self.page == 3:
            self.start_install()
            return
        self.show_page(min(4, self.page + 1))

    def start_install(self):
        disk = self.selected_disk()
        root = self.selected_root_partition()
        win_part = self.selected_windows_partition()
        if self.erase_mode.get_active():
            mode = "erase"
        elif self.auto_dual_mode.get_active():
            mode = "auto_dual"
        else:
            mode = "manual"
        config = {
            "install_mode": mode,
            "disk": disk[0] if disk else "",
            "root_partition": root[0] if root else "",
            "efi_partition": self.selected_efi_partition() or "",
            "windows_partition": win_part[0] if win_part else "",
            "nextstep_size_gb": int(self.size_slider.get_value()) if self.auto_dual_mode.get_active() else 0,
            "install_source": self.install_source.get_active_id() or "auto",
            "username": self.entries["username"].get_text().strip(),
            "full_name": self.entries["full_name"].get_text().strip(),
            "hostname": self.entries["hostname"].get_text().strip(),
            "password": self.entries["password"].get_text(),
            "encryption_password": self.entries[
                "encryption_password"
            ].get_text()
            if self.encrypt.get_active()
            else "",
            "timezone": self.timezone.get_text().strip() or "UTC",
            "encrypt": self.encrypt.get_active(),
            "secure_boot": self.secure_boot.get_active(),
        }
        handle, self.config_path = tempfile.mkstemp(
            prefix="nextstep-", suffix=".json"
        )
        os.fchmod(handle, 0o600)
        with os.fdopen(handle, "w") as stream:
            json.dump(config, stream)
        self.progress_path = os.path.join(
            "/run/nextstep-installer",
            os.path.basename(self.config_path) + ".progress",
        )
        self.show_page(4)
        try:
            self.process = subprocess.Popen(
                [
                    "sudo",
                    "-n",
                    "/usr/local/sbin/nextstep-installer-backend",
                    self.config_path,
                ],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
        except Exception as exc:
            try:
                os.unlink(self.config_path)
            except OSError:
                pass
            self.status.set_text(f"Could not start installation: {exc}")
            self.show_failure_action()
            return
        GLib.timeout_add(500, self.poll_progress)

    def replace_next_action(self, label, callback):
        self.next.set_visible(True)
        self.next.set_label(label)
        self.next.disconnect(self.next_handler)
        self.next_handler = self.next.connect("clicked", callback)

    def show_failure_action(self):
        self.replace_next_action("Close", lambda *_: self.close())

    def poll_progress(self):
        if self.progress_path and os.path.exists(self.progress_path):
            try:
                with open(self.progress_path, encoding="utf-8") as stream:
                    line = stream.read().strip().splitlines()[-1]
                percent, text = line.split("|", 1)
                self.progress.set_fraction(max(0, min(100, int(percent))) / 100)
                self.progress.set_text(f"{percent}%")
                self.status.set_text(text)
            except Exception:
                pass
        if self.process and self.process.poll() is not None:
            if self.process.returncode == 0:
                self.progress.set_fraction(1)
                self.progress.set_text("Complete")
                self.status.set_text(
                    "Installation is complete. Remove the USB drive and restart."
                )
                self.replace_next_action(
                    "Restart",
                    lambda *_: subprocess.Popen(
                        ["sudo", "-n", "/usr/bin/systemctl", "reboot"]
                    ),
                )
            else:
                try:
                    os.unlink(self.config_path)
                except OSError:
                    pass
                details = self.install_log_tail()
                message = (
                    "Installation stopped before completion. No command window is "
                    "required; the detailed log is available at "
                    "/run/nextstep-installer/install.log."
                )
                if details:
                    message += f"\n\nLast log lines:\n{details}"
                self.error(
                    message
                )
                self.status.set_text(
                    "Installation failed. Review the log, then close setup."
                )
                self.show_failure_action()
            return False
        return True


class App(Gtk.Application):
    def __init__(self):
        super().__init__(application_id="org.nextstep.Setup")

    def do_activate(self):
        window = Setup(self)
        window.show_all()


App().run(None)
