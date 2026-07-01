#!/usr/bin/env bash
# Patch QWasmWindow::setVisible() to release pointer capture on sibling
# windows when a popup becomes visible. Without this, pointer events are
# captured by the parent window's canvas element and never reach the
# popup menu, causing hover/focus to not work.
set -euo pipefail
FILE="${1:?Usage: patch-qt-popup-pointer.sh <qwasmwindow.cpp>}"

python3 - "$FILE" << 'PYEOF'
import sys

f = sys.argv[1]
code = open(f).read()

old = """    if (visible)
        applyWindowState();
}"""

new = """    if (visible) {
        // Release pointer capture on any element that has it, so that
        // popup windows (menus, dialogs) can receive pointer events.
        // Without this, setPointerCapture() on the parent window's canvas
        // captures all pointermove events and the popup never receives
        // hover/focus.
        if (window()->flags().testFlag(Qt::Popup)) {
            emscripten::val doc = emscripten::val::global("document");
            emscripten::val active = doc["activeElement"];
            if (active.isArray() || !active.isUndefined()) {
                auto tagName = active["tagName"];
                if (!tagName.isUndefined() && tagName.as<std::string>() == "CANVAS") {
                    for (int i = 1; i <= 10; ++i) {
                        try { active.call<void>("releasePointerCapture", i); } catch (...) {}
                    }
                }
            }
        }
        applyWindowState();
    }
}"""

if old in code:
    code = code.replace(old, new)
    open(f, 'w').write(code)
    print(f"Patched {f}: release pointer capture on popup visible")
else:
    print(f"WARNING: Could not find target in {f}")
    sys.exit(1)
PYEOF
