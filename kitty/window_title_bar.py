"""The title line of a split with a PDF or EPUB file in the color of the page. Kitty loads this file at the start.

kitty.conf shows the result as {custom}; it is empty for all other windows, which keep the colors set there.
"""
from kitty.fast_data_types import add_timer, get_boss, remove_timer, wcswidth

pages = {}  # window id: the color in its title line
timer = None


def page_color(window):
    """The color in all four corners of the window, or None if they differ or show the background of the terminal."""
    screen = window.screen
    corners = {screen.line(y).cursor_from(x).bg for y in (0, screen.lines - 1) for x in (0, screen.columns - 1)}
    color = corners.pop()
    return screen.color_profile.as_color(color) if color and not corners else None


def check(timer_id):
    """Kitty draws the title again only if it changes, so look whether the page has another color, for example a new theme."""
    global timer
    for number, color in tuple(pages.items()):
        window = get_boss().window_id_map.get(number)
        if window is None:
            del pages[number]
        elif page_color(window) != color:
            tab = window.tabref()
            window.update_title_bar(is_active=tab is not None and tab.active_window is window)
    if not pages:
        remove_timer(timer)
        timer = None


def draw_window_title(data):
    global timer
    window = get_boss().window_id_map.get(data.window_id)
    if window is None or not ('bookokrat' in data.title or data.title.lower().endswith(('.pdf', '.epub'))):
        pages.pop(data.window_id, None)
        return ''
    color = pages[data.window_id] = page_color(window)
    if timer is None:
        timer = add_timer(check, 0.03, True)
    if color is None:
        return ''
    light = 0.299 * color.red + 0.587 * color.green + 0.114 * color.blue > 128
    text = (0 if light else 255) if data.is_active else (110 if light else 136)
    left = max(0, window.screen.columns - wcswidth(data.title)) // 2
    return (f'\x1b[48;2;{color.red};{color.green};{color.blue}m\x1b[38;2;{text};{text};{text}m'
            + ' ' * left + data.title + ' ' * window.screen.columns)
