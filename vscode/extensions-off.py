#!/usr/bin/env python3
"""Switches the VS Code extensions off that cost time and aren't needed.

    extensions-off.py          switch them off
    extensions-off.py undo     switch them on again
    extensions-off.py check    says with its exit code whether they are off

GitLens took 0.4 s at the start (25 December 2026, measured while the processor was busy). Git Graph and Git History Diff
show the history too. This does the same as "Disable" in the list of extensions and counts from the next start.
LaTeX Workshop took 1.0 s. It is uninstalled, and simpletex does the part that was used.
"""
import json, os, sqlite3, sys

OFF = ["eamodio.gitlens"]
user = os.path.expanduser("~/.config/Code - OSS/User")
known = json.load(open(os.path.expanduser("~/.vscode-oss/extensions/extensions.json")))
known = {e["identifier"]["id"].lower(): e["identifier"] for e in known}
undo = sys.argv[1:] == ["undo"]
if sys.argv[1:] == ["check"]:
    with sqlite3.connect(user + "/globalStorage/state.vscdb", timeout=10) as db:
        row = db.execute("SELECT value FROM ItemTable WHERE key = 'extensionsIdentifiers/disabled'").fetchone()
    off = [e["id"].lower() for e in json.loads(row[0])] if row else []
    sys.exit(any(i in known and i not in off for i in OFF))

def change(file, key, ids, add):
    """Add these extensions to a list in VS Code's storage, or take them out."""
    with sqlite3.connect(file, timeout=10) as db:
        row = db.execute("SELECT value FROM ItemTable WHERE key = ?", (key,)).fetchone()
        old = json.loads(row[0]) if row else []
        new = [e for e in old if e["id"].lower() not in ids] + ([known[i] for i in ids if i in known] if add else [])
        if new != old:
            db.execute("INSERT OR REPLACE INTO ItemTable (key, value) VALUES (?, ?)", (key, json.dumps(new)))

change(user + "/globalStorage/state.vscdb", "extensionsIdentifiers/disabled", OFF, not undo)
print("On again:" if undo else "Off:", ", ".join(i for i in OFF if i in known))
