#!/usr/bin/env python3
import json
import subprocess
import sys


def read_json(args):
    try:
        raw = subprocess.check_output(args, stderr=subprocess.DEVNULL, text=True)
    except Exception:
        return {}
    try:
        return json.loads(raw)
    except json.JSONDecodeError:
        return {}


def main():
    workspace = read_json(["hyprctl", "-j", "activeworkspace"])
    workspace_id = workspace.get("id")
    if workspace_id in (None, ""):
        text = "Flow 01"
    elif isinstance(workspace_id, int) and workspace_id > 0:
        text = f"Flow {workspace_id:02d}"
    else:
        name = str(workspace.get("name", "")).strip()
        text = name if name else "Flow 01"
    json.dump({"text": text, "tooltip": text}, sys.stdout)


if __name__ == "__main__":
    main()
