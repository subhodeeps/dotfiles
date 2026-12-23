"""Ctrl+V: paste text, or pass Ctrl+V to the program if the clipboard has no text.

Claude Code reads an image from the clipboard itself when it receives Ctrl+V.
"""
from kittens.tui.handler import result_handler


def main(args):
    pass


@result_handler(no_ui=True)
def handle_result(args, answer, window_id, boss):
    from kitty.clipboard import get_clipboard_string
    if get_clipboard_string():
        boss.paste_from_clipboard()
    elif window := boss.window_id_map.get(window_id):
        window.send_key('ctrl+v')
