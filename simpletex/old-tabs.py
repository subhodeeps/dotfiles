#!/usr/bin/env python3
"""PDF tabs of closed windows that belong to LaTeX Workshop, or to the first version of SimpleTeX, get its viewer."""
import glob, os, re, sqlite3

KEY = "memento/workbench.parts.editor"
OLD = [(r"latex-workshop-pdf-hook|texSync\.pdf", "simpletex.pdf"), (r"james-yu\.latex-workshop|dotfiles\.tex-sync", "dotfiles.simpletex")]
for file in glob.glob(os.path.expanduser("~/.config/Code - OSS/User/workspaceStorage/*/state.vscdb")):
    with sqlite3.connect(file, timeout=5) as db:
        row = db.execute("SELECT value FROM ItemTable WHERE key = ?", (KEY,)).fetchone()
        if not row:
            continue
        new = row[0]
        for pattern, name in OLD:
            new = re.sub(pattern, name, new, flags=re.IGNORECASE)
        if new != row[0]:
            db.execute("UPDATE ItemTable SET value = ? WHERE key = ?", (new, KEY))
