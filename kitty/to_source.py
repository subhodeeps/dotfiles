#!/usr/bin/env python3
"""Move the micro in the same Kitty tab to a line: to_source.py LINE. bookokrat calls it (synctex_editor in its config).

It writes Kitty's remote control codes to the terminal and asks for no answer, which bookokrat would read as keys.
"""
import json
import sys

EDITOR = 'cmdline:micro and state:parent_active'


def send(terminal, command, **payload):
    message = {'cmd': command, 'version': [0, 26, 0], 'no_response': True, 'payload': {'match': EDITOR, **payload}}
    terminal.write(f'\033P@kitty-cmd{json.dumps(message)}\033\\')


with open('/dev/tty', 'w') as terminal:
    send(terminal, 'send-text', data=f'text:\x05goto {int(sys.argv[1])}\r')  # Ctrl+E opens the command line of micro
    send(terminal, 'focus-window')
