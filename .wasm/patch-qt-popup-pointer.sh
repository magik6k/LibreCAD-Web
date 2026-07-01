#!/usr/bin/env bash
# Patch Qt wasm platform plugin to fix pointer capture on popup menus.
#
# Problem: ClientArea::processPointer calls setPointerCapture() on pointerdown,
# which captures ALL subsequent pointermove events to that window's canvas.
# When a popup menu appears, it cannot receive hover/click events because the
# parent window's canvas has captured the pointer. This affects both first-level
# and second-level (nested) popup menus.
#
# Fix 1 (qwasmwindowclientarea.cpp): Don't call setPointerCapture for popup
# windows. Popups should never capture the pointer because they need to
# coexist with submenus and other popups. The main window still captures
# the pointer for drag operations (scrollbars, drawing, etc.).
#
# Fix 2 (qwasmwindow.cpp): When a popup window becomes visible, release
# pointer capture on ALL canvas elements (not just document.activeElement).
# This handles the case where the main window has captured the pointer
# when the user clicks a menu bar item.
set -euo pipefail

CLIENTAREA_FILE="${1:?Usage: patch-qt-popup-pointer.sh <qwasmwindowclientarea.cpp>}"
WINDOW_FILE="${2:?Usage: patch-qt-popup-pointer.sh <qwasmwindow.cpp>}"

python3 - "$CLIENTAREA_FILE" "$WINDOW_FILE" << 'PYEOF'
import sys

clientarea_file = sys.argv[1]
window_file = sys.argv[2]

# --- Fix 1: Don't call setPointerCapture for popup windows ---
code = open(clientarea_file).read()

old_down = """    case EventType::PointerDown:
        m_element.call<void>("setPointerCapture", event.pointerId);"""

new_down = """    case EventType::PointerDown:
        // Don't capture pointer for popup windows — they need to coexist
        // with submenus and other popups that must receive pointer events.
        if (!m_window->window()->flags().testFlag(Qt::Popup))
            m_element.call<void>("setPointerCapture", event.pointerId);"""

old_up = """    case EventType::PointerUp:
        m_element.call<void>("releasePointerCapture", event.pointerId);"""

new_up = """    case EventType::PointerUp:
        if (!m_window->window()->flags().testFlag(Qt::Popup))
            m_element.call<void>("releasePointerCapture", event.pointerId);"""

if old_down in code and old_up in code:
    code = code.replace(old_down, new_down)
    code = code.replace(old_up, new_up)
    open(clientarea_file, 'w').write(code)
    print(f"Patched {clientarea_file}: skip setPointerCapture for popups")
else:
    print(f"ERROR: Could not find targets in {clientarea_file}")
    sys.exit(1)

# --- Fix 2: Release pointer capture on ALL canvases when popup appears ---
code = open(window_file).read()

old = """    if (visible)
        applyWindowState();
}"""

new = """    if (visible) {
        // Release pointer capture on ALL canvas elements when a popup
        // becomes visible. The main window's canvas may have captured
        // the pointer when the user clicked a menu bar item. Without
        // releasing, the popup cannot receive pointermove (hover) events.
        if (window()->flags().testFlag(Qt::Popup)) {
            emscripten::val doc = emscripten::val::global("document");
            emscripten::val canvases = doc.call<emscripten::val>(
                "getElementsByTagName", emscripten::val("canvas"));
            int len = canvases["length"].as<int>();
            for (int i = 0; i < len; ++i) {
                emscripten::val canvas = canvases[i];
                for (int p = 1; p <= 10; ++p) {
                    if (canvas.call<bool>("hasPointerCapture", p))
                        canvas.call<void>("releasePointerCapture", p);
                }
            }
        }
        applyWindowState();
    }
}"""

if old in code:
    code = code.replace(old, new)
    open(window_file, 'w').write(code)
    print(f"Patched {window_file}: release all pointer captures on popup visible")
else:
    print(f"ERROR: Could not find target in {window_file}")
    sys.exit(1)
PYEOF
