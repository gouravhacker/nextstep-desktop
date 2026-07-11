#!/usr/bin/env python3
import json
import os
import shutil
import subprocess
import threading
import time
import urllib.error
import urllib.parse
import urllib.request

import gi

gi.require_version("Gtk", "3.0")
from gi.repository import Gio, GLib, Gtk, Pango


API_BASE = "http://127.0.0.1:11434"
DEFAULT_MODEL = "llama3.2:1b"
PROVIDER_CATALOG_URL = "https://github.com/cheahjs/free-llm-api-resources"
CLOUD_PROVIDERS = {
    "openrouter": {
        "name": "OpenRouter",
        "base_url": "https://openrouter.ai/api/v1",
        "model": "openai/gpt-oss-20b:free",
    },
    "groq": {
        "name": "Groq",
        "base_url": "https://api.groq.com/openai/v1",
        "model": "openai/gpt-oss-20b",
    },
    "custom": {
        "name": "Custom OpenAI-compatible",
        "base_url": "",
        "model": "",
    },
}


class OllamaClient:
    @staticmethod
    def request(path, payload=None, timeout=10):
        body = None
        headers = {}
        if payload is not None:
            body = json.dumps(payload).encode("utf-8")
            headers["Content-Type"] = "application/json"
        request = urllib.request.Request(
            f"{API_BASE}{path}", data=body, headers=headers
        )
        with urllib.request.urlopen(request, timeout=timeout) as response:
            return json.load(response)

    @staticmethod
    def stream(path, payload, timeout=600):
        request = urllib.request.Request(
            f"{API_BASE}{path}",
            data=json.dumps(payload).encode("utf-8"),
            headers={"Content-Type": "application/json"},
        )
        return urllib.request.urlopen(request, timeout=timeout)


class CloudClient:
    @staticmethod
    def stream(base_url, api_key, model, messages, timeout=600):
        parsed = urllib.parse.urlparse(base_url)
        if parsed.scheme != "https" or not parsed.netloc:
            raise ValueError("Cloud API addresses must use a valid HTTPS URL.")
        endpoint = f"{base_url.rstrip('/')}/chat/completions"
        request = urllib.request.Request(
            endpoint,
            data=json.dumps(
                {
                    "model": model,
                    "messages": messages,
                    "stream": True,
                }
            ).encode("utf-8"),
            headers={
                "Authorization": f"Bearer {api_key}",
                "Content-Type": "application/json",
                "Accept": "text/event-stream",
                "User-Agent": "NextStep-Local-AI/17",
            },
        )
        return urllib.request.urlopen(request, timeout=timeout)


class LocalAIWindow(Gtk.ApplicationWindow):
    def __init__(self, app):
        super().__init__(application=app, title="NextStep AI")
        screen = self.get_screen()
        self.set_default_size(
            min(1120, int(screen.get_width() * 0.9)),
            min(760, int(screen.get_height() * 0.86)),
        )
        self.set_position(Gtk.WindowPosition.CENTER)
        self.set_icon_name("nextstep-ai")

        self.messages = []
        self.engine_process = None
        self.active_response = None
        self.cancel_event = threading.Event()
        self.busy = False

        self.install_css()
        self.build_ui()
        self.connect("destroy", self.on_destroy)
        GLib.idle_add(self.refresh_models)

    def install_css(self):
        css = Gtk.CssProvider()
        css.load_from_data(
            b"""
            window {
                background: #f4f6f9;
                color: #1d2430;
                font-family: 'Inter', 'Noto Sans', sans-serif;
            }
            headerbar {
                background: #ffffff;
                border-bottom: 1px solid #dfe3e8;
                box-shadow: none;
            }
            .sidebar {
                background: #ffffff;
                border-right: 1px solid #dfe3e8;
                padding: 22px;
            }
            .section-title {
                font-size: 13px;
                font-weight: 700;
                color: #3a4350;
            }
            .muted {
                color: #727b88;
                font-size: 12px;
            }
            .privacy {
                background: #e8f6ed;
                color: #176b3a;
                border: 1px solid #b8dfc7;
                border-radius: 8px;
                padding: 8px 10px;
                font-weight: 600;
            }
            .offline {
                background: #fff2df;
                color: #8b5300;
                border: 1px solid #f0cf9d;
                border-radius: 8px;
                padding: 8px 10px;
            }
            .cloud {
                background: #eaf2ff;
                color: #1855a0;
                border: 1px solid #bdd2f1;
                border-radius: 8px;
                padding: 8px 10px;
                font-weight: 600;
            }
            .chat-area {
                background: #f8fafc;
                padding: 22px;
            }
            textview, textview text {
                background: #ffffff;
                color: #1d2430;
            }
            .transcript {
                border: 1px solid #dfe3e8;
                border-radius: 8px;
            }
            .composer {
                background: #ffffff;
                border: 1px solid #cfd5dd;
                border-radius: 8px;
                padding: 6px;
            }
            entry {
                background: transparent;
                border: none;
                box-shadow: none;
                padding: 8px;
            }
            entry.cloud-entry {
                background: #ffffff;
                border: 1px solid #cfd5dd;
                border-radius: 6px;
                padding: 8px;
            }
            button {
                border-radius: 7px;
                padding: 7px 12px;
            }
            button.suggested-action {
                background: #1769d2;
                color: #ffffff;
                border: none;
            }
            button.suggested-action:hover {
                background: #1158b3;
            }
            combobox {
                background: #ffffff;
                border-radius: 6px;
            }
            progressbar trough {
                background: #e3e7ec;
                border-radius: 4px;
                min-height: 6px;
            }
            progressbar progress {
                background: #1769d2;
                border-radius: 4px;
                min-height: 6px;
            }
            """
        )
        Gtk.StyleContext.add_provider_for_screen(
            self.get_screen(), css, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
        )

    def build_ui(self):
        header = Gtk.HeaderBar()
        header.set_show_close_button(True)
        header.set_title("NextStep AI")
        header.set_subtitle("Private chat on this computer")
        self.header = header
        self.set_titlebar(header)

        new_button = Gtk.Button.new_from_icon_name(
            "document-new-symbolic", Gtk.IconSize.BUTTON
        )
        new_button.set_tooltip_text("New conversation")
        new_button.connect("clicked", self.new_conversation)
        header.pack_start(new_button)

        refresh_button = Gtk.Button.new_from_icon_name(
            "view-refresh-symbolic", Gtk.IconSize.BUTTON
        )
        refresh_button.set_tooltip_text("Refresh local models")
        refresh_button.connect("clicked", lambda *_: self.refresh_models())
        header.pack_end(refresh_button)

        outer = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL)
        self.add(outer)

        sidebar = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12)
        sidebar.get_style_context().add_class("sidebar")
        sidebar.set_size_request(300, -1)
        outer.pack_start(sidebar, False, False, 0)

        mode_title = Gtk.Label(label="AI SOURCE", xalign=0)
        mode_title.get_style_context().add_class("section-title")
        sidebar.pack_start(mode_title, False, False, 0)

        self.mode_combo = Gtk.ComboBoxText()
        self.mode_combo.append("local", "Local AI")
        self.mode_combo.append("cloud", "Cloud API")
        self.mode_combo.set_active_id("local")
        self.mode_combo.connect("changed", self.on_mode_changed)
        sidebar.pack_start(self.mode_combo, False, False, 0)

        privacy = Gtk.Label(label="Local-only conversation", xalign=0)
        privacy.get_style_context().add_class("privacy")
        self.privacy_label = privacy
        sidebar.pack_start(privacy, False, False, 0)

        privacy_detail = Gtk.Label(
            label=(
                "Prompts and replies are sent only to the Ollama service on "
                "127.0.0.1. Model downloads occur only when you request one."
            ),
            xalign=0,
        )
        privacy_detail.set_line_wrap(True)
        privacy_detail.set_max_width_chars(32)
        privacy_detail.set_size_request(240, -1)
        privacy_detail.get_style_context().add_class("muted")
        self.privacy_detail = privacy_detail
        sidebar.pack_start(privacy_detail, False, False, 0)

        self.source_stack = Gtk.Stack()
        self.source_stack.set_transition_type(
            Gtk.StackTransitionType.CROSSFADE
        )
        sidebar.pack_start(self.source_stack, False, False, 0)

        local_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10)
        local_box.set_margin_top(6)
        model_title = Gtk.Label(label="MODEL", xalign=0)
        model_title.get_style_context().add_class("section-title")
        local_box.pack_start(model_title, False, False, 0)

        self.model_combo = Gtk.ComboBoxText()
        self.model_combo.set_hexpand(True)
        local_box.pack_start(self.model_combo, False, False, 0)

        pull_button = Gtk.Button(label="Add a local model")
        pull_button.connect("clicked", self.show_pull_dialog)
        local_box.pack_start(pull_button, False, False, 0)

        self.pull_progress = Gtk.ProgressBar()
        self.pull_progress.set_no_show_all(True)
        local_box.pack_start(self.pull_progress, False, False, 0)
        self.source_stack.add_named(local_box, "local")

        cloud_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        cloud_box.set_margin_top(6)

        provider_title = Gtk.Label(label="PROVIDER", xalign=0)
        provider_title.get_style_context().add_class("section-title")
        cloud_box.pack_start(provider_title, False, False, 0)

        self.provider_combo = Gtk.ComboBoxText()
        for provider_id, provider in CLOUD_PROVIDERS.items():
            self.provider_combo.append(provider_id, provider["name"])
        self.provider_combo.set_active_id("openrouter")
        self.provider_combo.connect("changed", self.on_provider_changed)
        cloud_box.pack_start(self.provider_combo, False, False, 0)

        self.cloud_url = Gtk.Entry()
        self.cloud_url.set_placeholder_text("HTTPS API base URL")
        self.cloud_url.get_style_context().add_class("cloud-entry")
        cloud_box.pack_start(self.cloud_url, False, False, 0)

        self.cloud_model = Gtk.Entry()
        self.cloud_model.set_placeholder_text("Provider model ID")
        self.cloud_model.get_style_context().add_class("cloud-entry")
        cloud_box.pack_start(self.cloud_model, False, False, 0)

        self.cloud_key = Gtk.Entry()
        self.cloud_key.set_placeholder_text("API key for this session")
        self.cloud_key.set_visibility(False)
        self.cloud_key.set_input_purpose(Gtk.InputPurpose.PASSWORD)
        self.cloud_key.get_style_context().add_class("cloud-entry")
        cloud_box.pack_start(self.cloud_key, False, False, 0)

        key_note = Gtk.Label(
            label="The API key stays in memory and is never saved.", xalign=0
        )
        key_note.set_line_wrap(True)
        key_note.set_max_width_chars(32)
        key_note.get_style_context().add_class("muted")
        cloud_box.pack_start(key_note, False, False, 0)

        catalog_button = Gtk.Button(label="Find free API providers")
        catalog_button.set_tooltip_text(
            "Open the free LLM API resource catalog"
        )
        catalog_button.connect("clicked", self.open_provider_catalog)
        cloud_box.pack_start(catalog_button, False, False, 0)
        self.source_stack.add_named(cloud_box, "cloud")
        self.on_provider_changed()

        self.engine_status = Gtk.Label(
            label="Checking the local engine...", xalign=0
        )
        self.engine_status.set_line_wrap(True)
        self.engine_status.set_max_width_chars(32)
        self.engine_status.set_size_request(240, -1)
        self.engine_status.get_style_context().add_class("offline")
        sidebar.pack_end(self.engine_status, False, False, 0)

        chat = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=14)
        chat.get_style_context().add_class("chat-area")
        outer.pack_start(chat, True, True, 0)

        self.transcript = Gtk.TextView()
        self.transcript.set_editable(False)
        self.transcript.set_cursor_visible(False)
        self.transcript.set_wrap_mode(Gtk.WrapMode.WORD_CHAR)
        self.transcript.set_left_margin(20)
        self.transcript.set_right_margin(20)
        self.transcript.set_top_margin(18)
        self.transcript.set_bottom_margin(18)
        self.transcript.get_style_context().add_class("transcript")
        self.transcript_buffer = self.transcript.get_buffer()
        self.transcript_buffer.create_tag(
            "role", weight=Pango.Weight.BOLD, foreground="#1769d2"
        )
        self.transcript_buffer.create_tag(
            "assistant-role", weight=Pango.Weight.BOLD, foreground="#5d4bb2"
        )
        self.transcript_buffer.create_tag(
            "system", foreground="#727b88", style=Pango.Style.ITALIC
        )

        scroller = Gtk.ScrolledWindow()
        scroller.set_policy(Gtk.PolicyType.AUTOMATIC, Gtk.PolicyType.AUTOMATIC)
        scroller.add(self.transcript)
        chat.pack_start(scroller, True, True, 0)

        self.append_system(
            "Choose an installed model, or add a small local model to begin."
        )

        composer = Gtk.Box(spacing=6)
        composer.get_style_context().add_class("composer")
        self.prompt = Gtk.Entry()
        self.prompt.set_placeholder_text("Ask something...")
        self.prompt.connect("activate", self.send_message)
        composer.pack_start(self.prompt, True, True, 0)

        self.stop_button = Gtk.Button.new_from_icon_name(
            "media-playback-stop-symbolic", Gtk.IconSize.BUTTON
        )
        self.stop_button.set_tooltip_text("Stop response")
        self.stop_button.set_sensitive(False)
        self.stop_button.connect("clicked", self.stop_response)
        composer.pack_start(self.stop_button, False, False, 0)

        self.send_button = Gtk.Button.new_from_icon_name(
            "mail-send-symbolic", Gtk.IconSize.BUTTON
        )
        self.send_button.set_tooltip_text("Send")
        self.send_button.get_style_context().add_class("suggested-action")
        self.send_button.connect("clicked", self.send_message)
        composer.pack_start(self.send_button, False, False, 0)
        chat.pack_end(composer, False, False, 0)

        self.activity = Gtk.Label(label="Ready", xalign=0)
        self.activity.get_style_context().add_class("muted")
        chat.pack_end(self.activity, False, False, 0)

    def using_cloud(self):
        return self.mode_combo.get_active_id() == "cloud"

    def on_mode_changed(self, *_):
        cloud = self.using_cloud()
        self.source_stack.set_visible_child_name("cloud" if cloud else "local")
        self.privacy_label.get_style_context().remove_class("privacy")
        self.privacy_label.get_style_context().remove_class("cloud")
        if cloud:
            self.header.set_subtitle("Optional external AI providers")
            self.privacy_label.set_text("External provider mode")
            self.privacy_label.get_style_context().add_class("cloud")
            self.privacy_detail.set_text(
                "Prompts are sent to the selected provider. Review its privacy "
                "terms before using confidential information."
            )
            self.engine_status.set_text("Cloud API is opt-in")
            self.engine_status.get_style_context().remove_class("privacy")
            self.engine_status.get_style_context().remove_class("offline")
            self.engine_status.get_style_context().add_class("cloud")
            self.activity.set_text("Enter your provider key and model")
            if not self.messages:
                self.transcript_buffer.set_text("")
                self.append_system(
                    "Enter a provider key and model ID to begin. Prompts are "
                    "sent only after you press Send."
                )
        else:
            self.header.set_subtitle("Private chat on this computer")
            self.privacy_label.set_text("Local-only conversation")
            self.privacy_label.get_style_context().add_class("privacy")
            self.privacy_detail.set_text(
                "Prompts and replies are sent only to the Ollama service on "
                "127.0.0.1. Model downloads occur only when you request one."
            )
            self.engine_status.get_style_context().remove_class("cloud")
            self.engine_status.get_style_context().add_class("offline")
            if not self.messages:
                self.transcript_buffer.set_text("")
                self.append_system(
                    "Choose an installed model, or add a small local model "
                    "to begin."
                )
            self.refresh_models()
        return False

    def on_provider_changed(self, *_):
        provider = CLOUD_PROVIDERS.get(
            self.provider_combo.get_active_id(), CLOUD_PROVIDERS["custom"]
        )
        self.cloud_url.set_text(provider["base_url"])
        self.cloud_model.set_text(provider["model"])
        editable = self.provider_combo.get_active_id() == "custom"
        self.cloud_url.set_editable(editable)
        return False

    def open_provider_catalog(self, *_):
        try:
            Gio.AppInfo.launch_default_for_uri(
                PROVIDER_CATALOG_URL, None
            )
        except GLib.Error as exc:
            self.append_system(f"Could not open the provider catalog: {exc}")

    def append_tagged(self, heading, text, tag):
        end = self.transcript_buffer.get_end_iter()
        if self.transcript_buffer.get_char_count():
            self.transcript_buffer.insert(end, "\n\n")
            end = self.transcript_buffer.get_end_iter()
        self.transcript_buffer.insert_with_tags_by_name(
            end, f"{heading}\n", tag
        )
        self.transcript_buffer.insert(
            self.transcript_buffer.get_end_iter(), text
        )
        self.scroll_to_end()

    def append_system(self, text):
        end = self.transcript_buffer.get_end_iter()
        if self.transcript_buffer.get_char_count():
            self.transcript_buffer.insert(end, "\n\n")
            end = self.transcript_buffer.get_end_iter()
        self.transcript_buffer.insert_with_tags_by_name(end, text, "system")
        self.scroll_to_end()

    def begin_assistant(self):
        end = self.transcript_buffer.get_end_iter()
        self.transcript_buffer.insert(end, "\n\n")
        self.transcript_buffer.insert_with_tags_by_name(
            self.transcript_buffer.get_end_iter(), "NextStep AI\n", "assistant-role"
        )
        self.scroll_to_end()

    def append_assistant_chunk(self, text):
        self.transcript_buffer.insert(
            self.transcript_buffer.get_end_iter(), text
        )
        self.scroll_to_end()
        return False

    def scroll_to_end(self):
        mark = self.transcript_buffer.create_mark(
            None, self.transcript_buffer.get_end_iter(), False
        )
        self.transcript.scroll_mark_onscreen(mark)
        self.transcript_buffer.delete_mark(mark)

    def start_engine(self):
        try:
            OllamaClient.request("/api/tags", timeout=2)
            return True
        except Exception:
            pass
        if not shutil.which("ollama"):
            return False
        if self.engine_process is None or self.engine_process.poll() is not None:
            env = os.environ.copy()
            env["OLLAMA_HOST"] = "127.0.0.1:11434"
            self.engine_process = subprocess.Popen(
                ["ollama", "serve"],
                env=env,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                start_new_session=True,
            )
        for _ in range(20):
            try:
                OllamaClient.request("/api/tags", timeout=1)
                return True
            except Exception:
                time.sleep(0.25)
        return False

    def refresh_models(self):
        if self.using_cloud():
            self.activity.set_text("Cloud provider details are entered manually")
            return False
        self.activity.set_text("Checking local models...")
        threading.Thread(target=self._refresh_models_worker, daemon=True).start()
        return False

    def _refresh_models_worker(self):
        if not self.start_engine():
            GLib.idle_add(
                self._set_engine_error,
                "The local AI engine is unavailable. Install the Ollama package "
                "from App Store, then reopen this app.",
            )
            return
        try:
            data = OllamaClient.request("/api/tags")
            names = [model.get("name", "") for model in data.get("models", [])]
            names = sorted(name for name in names if name)
            GLib.idle_add(self._apply_models, names)
        except Exception as exc:
            GLib.idle_add(self._set_engine_error, f"Local engine error: {exc}")

    def _apply_models(self, names):
        previous = self.model_combo.get_active_text()
        self.model_combo.remove_all()
        for name in names:
            self.model_combo.append_text(name)
        if previous in names:
            self.model_combo.set_active(names.index(previous))
        elif names:
            self.model_combo.set_active(0)
        if self.using_cloud():
            return False
        self.engine_status.set_text("Local engine ready")
        self.engine_status.get_style_context().remove_class("cloud")
        self.engine_status.get_style_context().remove_class("offline")
        self.engine_status.get_style_context().add_class("privacy")
        self.activity.set_text(
            f"{len(names)} local model{'s' if len(names) != 1 else ''} available"
            if names
            else "No model installed yet"
        )
        return False

    def _set_engine_error(self, message):
        if self.using_cloud():
            return False
        self.engine_status.set_text(message)
        self.engine_status.get_style_context().remove_class("cloud")
        self.engine_status.get_style_context().remove_class("privacy")
        self.engine_status.get_style_context().add_class("offline")
        self.activity.set_text("Local engine unavailable")
        return False

    def show_pull_dialog(self, *_):
        dialog = Gtk.Dialog(
            title="Add a local model",
            transient_for=self,
            flags=Gtk.DialogFlags.MODAL,
        )
        dialog.add_button("Cancel", Gtk.ResponseType.CANCEL)
        dialog.add_button("Download", Gtk.ResponseType.OK)
        dialog.set_default_response(Gtk.ResponseType.OK)
        content = dialog.get_content_area()
        content.set_spacing(10)
        content.set_border_width(18)
        label = Gtk.Label(
            label=(
                "Enter an Ollama model name. llama3.2:1b is a practical "
                "starting point for lower-memory computers."
            ),
            xalign=0,
        )
        label.set_line_wrap(True)
        content.pack_start(label, False, False, 0)
        entry = Gtk.Entry(text=DEFAULT_MODEL)
        entry.set_activates_default(True)
        content.pack_start(entry, False, False, 0)
        dialog.show_all()
        response = dialog.run()
        model = entry.get_text().strip()
        dialog.destroy()
        if response == Gtk.ResponseType.OK and model:
            self.pull_model(model)

    def pull_model(self, model):
        if self.busy:
            return
        self.busy = True
        self.pull_progress.set_fraction(0)
        self.pull_progress.set_text("Preparing download...")
        self.pull_progress.set_show_text(True)
        self.pull_progress.show()
        self.activity.set_text(f"Downloading {model}...")
        threading.Thread(
            target=self._pull_model_worker, args=(model,), daemon=True
        ).start()

    def _pull_model_worker(self, model):
        if not self.start_engine():
            GLib.idle_add(self._finish_pull, "Local engine unavailable", False)
            return
        try:
            with OllamaClient.stream(
                "/api/pull", {"model": model, "stream": True}
            ) as response:
                for raw in response:
                    data = json.loads(raw.decode("utf-8"))
                    total = int(data.get("total") or 0)
                    completed = int(data.get("completed") or 0)
                    fraction = completed / total if total else 0
                    status = data.get("status", "Downloading...")
                    GLib.idle_add(
                        self._update_pull_progress, fraction, status
                    )
            GLib.idle_add(self._finish_pull, f"{model} is ready", True)
        except Exception as exc:
            GLib.idle_add(self._finish_pull, f"Download failed: {exc}", False)

    def _update_pull_progress(self, fraction, status):
        self.pull_progress.set_fraction(max(0, min(1, fraction)))
        self.pull_progress.set_text(status)
        return False

    def _finish_pull(self, status, success):
        self.busy = False
        self.activity.set_text(status)
        if success:
            self.pull_progress.set_fraction(1)
            self.refresh_models()
        else:
            self.pull_progress.hide()
            self.append_system(status)
        return False

    def send_message(self, *_):
        if self.busy:
            return
        prompt = self.prompt.get_text().strip()
        if not prompt:
            return
        if self.using_cloud():
            model = self.cloud_model.get_text().strip()
            base_url = self.cloud_url.get_text().strip()
            api_key = self.cloud_key.get_text().strip()
            if not base_url or not model or not api_key:
                self.append_system(
                    "Enter the cloud API address, model ID, and API key first."
                )
                return
            parsed = urllib.parse.urlparse(base_url)
            if parsed.scheme != "https" or not parsed.netloc:
                self.append_system("Cloud API addresses must use HTTPS.")
                return
        else:
            model = self.model_combo.get_active_text()
            if not model:
                self.append_system("Add or select a local model before sending.")
                return
            base_url = ""
            api_key = ""
        if not model:
            self.append_system("Add or select a local model before sending.")
            return
        self.prompt.set_text("")
        self.append_tagged("You", prompt, "role")
        self.messages.append({"role": "user", "content": prompt})
        self.begin_assistant()
        self.busy = True
        self.cancel_event.clear()
        self.send_button.set_sensitive(False)
        self.stop_button.set_sensitive(True)
        self.activity.set_text(f"Thinking with {model}...")
        if self.using_cloud():
            threading.Thread(
                target=self._cloud_chat_worker,
                args=(base_url, api_key, model),
                daemon=True,
            ).start()
        else:
            threading.Thread(
                target=self._chat_worker, args=(model,), daemon=True
            ).start()

    def _chat_worker(self, model):
        response_text = []
        try:
            self.active_response = OllamaClient.stream(
                "/api/chat",
                {
                    "model": model,
                    "messages": self.messages,
                    "stream": True,
                },
            )
            with self.active_response as response:
                for raw in response:
                    if self.cancel_event.is_set():
                        break
                    data = json.loads(raw.decode("utf-8"))
                    chunk = data.get("message", {}).get("content", "")
                    if chunk:
                        response_text.append(chunk)
                        GLib.idle_add(self.append_assistant_chunk, chunk)
            if response_text:
                self.messages.append(
                    {"role": "assistant", "content": "".join(response_text)}
                )
            GLib.idle_add(self._finish_chat, self.cancel_event.is_set(), None)
        except Exception as exc:
            GLib.idle_add(self._finish_chat, False, str(exc))
        finally:
            self.active_response = None

    def _cloud_chat_worker(self, base_url, api_key, model):
        response_text = []
        try:
            self.active_response = CloudClient.stream(
                base_url, api_key, model, self.messages
            )
            with self.active_response as response:
                for raw in response:
                    if self.cancel_event.is_set():
                        break
                    line = raw.decode("utf-8", errors="replace").strip()
                    if not line.startswith("data:"):
                        continue
                    payload = line[5:].strip()
                    if payload == "[DONE]":
                        break
                    data = json.loads(payload)
                    choices = data.get("choices") or []
                    if not choices:
                        continue
                    chunk = choices[0].get("delta", {}).get("content", "")
                    if chunk:
                        response_text.append(chunk)
                        GLib.idle_add(self.append_assistant_chunk, chunk)
            if response_text:
                self.messages.append(
                    {"role": "assistant", "content": "".join(response_text)}
                )
            GLib.idle_add(self._finish_chat, self.cancel_event.is_set(), None)
        except urllib.error.HTTPError as exc:
            message = f"Cloud API returned HTTP {exc.code}"
            GLib.idle_add(self._finish_chat, False, message)
        except Exception as exc:
            GLib.idle_add(self._finish_chat, False, str(exc))
        finally:
            self.active_response = None

    def _finish_chat(self, cancelled, error):
        self.busy = False
        self.send_button.set_sensitive(True)
        self.stop_button.set_sensitive(False)
        if error:
            self.append_system(f"Model error: {error}")
            self.activity.set_text("Response failed")
        elif cancelled:
            self.append_system("Response stopped.")
            self.activity.set_text("Stopped")
        else:
            self.activity.set_text("Ready")
        self.prompt.grab_focus()
        return False

    def stop_response(self, *_):
        self.cancel_event.set()
        if self.active_response is not None:
            try:
                self.active_response.close()
            except Exception:
                pass

    def new_conversation(self, *_):
        if self.busy:
            return
        self.messages.clear()
        self.transcript_buffer.set_text("")
        if self.using_cloud():
            self.append_system(
                "New cloud conversation. Messages are sent to the selected "
                "provider; chat history and the API key are not saved locally."
            )
        else:
            self.append_system(
                "New private conversation. Chat history is kept only in memory."
            )
        self.prompt.grab_focus()

    def on_destroy(self, *_):
        self.stop_response()
        self.cloud_key.set_text("")
        if self.engine_process is not None and self.engine_process.poll() is None:
            self.engine_process.terminate()


class LocalAIApp(Gtk.Application):
    def __init__(self):
        super().__init__(application_id="org.nextstep.LocalAI")

    def do_activate(self):
        window = LocalAIWindow(self)
        window.show_all()


if __name__ == "__main__":
    LocalAIApp().run(None)
