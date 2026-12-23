"""Open a PDF or EPUB file named on the screen in bookokrat, in a split on the right.

Used by the hints kitten (see kitty.conf). A name with spaces is found only between quotes.
"""
import os
import re

BOOKOKRAT = os.path.expanduser('~/.local/bin/bookokrat')
END = r'\.(?:pdf|epub)(?!\w)'
# Kitty ends a line that it wrapped itself with \r and fills lines with null bytes, so a name may contain both.
NAME = re.compile(
    rf'''(?P<quote>["'`])(?P<quoted>[^"'`\n]+?{END})(?P=quote)'''
    rf'''|(?P<plain>[^ \t\n\v\f"'`()<>\[\]{{}}|│,;=]+?{END})''', re.IGNORECASE)


def mark(text, args, Mark, extra_cli_args, *a):
    index = 0
    for m in NAME.finditer(text):
        group = 'quoted' if m['quoted'] else 'plain'
        start, end = m.span(group)
        while text[start] in '\0\r@':
            start += 1
        name = re.sub(r'[\0\r]', '', text[start:end])
        if '://' in name:
            continue
        yield Mark(index, start, end, name, {})
        index += 1


def find(name, folder):
    return os.path.normpath(os.path.join(folder, os.path.expanduser(name)))


def handle_result(args, data, target_window_id, boss, extra_cli_args, *a):
    window = boss.window_id_map.get(target_window_id)
    folder = (window and window.cwd_of_child) or os.path.expanduser('~')
    for name in filter(None, data['match']):
        path = find(name, folder)
        if os.path.isfile(path):
            # Only the layout "splits" can put a window on the right. Leave tabs that already have several windows.
            tab = window and window.tabref()
            if tab and tab.num_window_groups == 1:
                tab.goto_layout('splits')
            boss.launch('--type=window', '--location=vsplit', '--spacing=padding=0', '--cwd', os.path.dirname(path),
                        '--title', os.path.basename(path), BOOKOKRAT, '--zen-mode', path)
        else:
            boss.show_error('File not found', path)
