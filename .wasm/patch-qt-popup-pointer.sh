#!/usr/bin/env bash
# Patch Qt wasm platform plugin to fix popup menu event delivery.
#
# Problem: Popup canvases have CSS pointer-events:none, so browser pointer
# events fall through to the main window's canvas. The main canvas delivers
# events to the main window via QWindowSystemInterface::handleMouseEvent().
# Qt's popup routing delivers to the first popup but NOT to submenus, so
# second-level menus never receive hover/click events.
#
# Fix: In ClientArea::deliverEvent, when a popup is open, find the popup
# window whose geometry contains the mouse position and deliver the event
# to that popup instead of the main window. If the mouse is not inside any
# popup but popups are open, deliver to the topmost popup (mimics desktop
# Qt's mouse grab behavior where the popup receives all mouse events,
# including those in the gap between parent menu and submenu).
set -euo pipefail
FILE="${1:?Usage: patch-qt-popup-pointer.sh <qwasmwindowclientarea.cpp>}"

python3 - "$FILE" << 'PYEOF'
import sys

f = sys.argv[1]
code = open(f).read()

old = """    if (event.pointerType == PointerType::Mouse) {
        const QEvent::Type eventType =
                MouseEvent::mouseEventTypeFromEventType(event.type, WindowArea::Client);

        return eventType != QEvent::None
                && QWindowSystemInterface::handleMouseEvent(
                        m_window->window(), QWasmIntegration::getTimestamp(),
                        m_window->window()->mapFromGlobal(targetPointClippedToScreen),
                        targetPointClippedToScreen, event.mouseButtons, event.mouseButton,
                        eventType, event.modifiers);
    }"""

new = """    if (event.pointerType == PointerType::Mouse) {
        const QEvent::Type eventType =
                MouseEvent::mouseEventTypeFromEventType(event.type, WindowArea::Client);

        if (eventType == QEvent::None)
            return false;

        // When popup menus are open, deliver mouse events to the popup
        // window under the cursor instead of the main window. Popup canvases
        // have pointer-events:none so events fall through to the main canvas,
        // but Qt's event routing only reaches the first popup, not submenus.
        // By checking geometry here, we mimic desktop Qt's mouse grab.
        QWindow *targetWindow = m_window->window();
        QWindow *topmostPopup = nullptr;
        const QWindowList &allWindows = QGuiApplication::allWindows();
        for (int i = allWindows.size() - 1; i >= 0; --i) {
            QWindow *w = allWindows[i];
            if (!w->isVisible() || !w->flags().testFlag(Qt::Popup))
                continue;
            if (!topmostPopup)
                topmostPopup = w;
            if (w->geometry().contains(targetPointClippedToScreen.toPoint())) {
                targetWindow = w;
                break;
            }
        }
        // If mouse is not inside any popup but popups are open, deliver
        // to topmost popup (mouse grab behavior for gap between menus).
        if (targetWindow == m_window->window() && topmostPopup)
            targetWindow = topmostPopup;

        return QWindowSystemInterface::handleMouseEvent(
                targetWindow, QWasmIntegration::getTimestamp(),
                targetWindow->mapFromGlobal(targetPointClippedToScreen),
                targetPointClippedToScreen, event.mouseButtons, event.mouseButton,
                eventType, event.modifiers);
    }"""

if old in code:
    code = code.replace(old, new)
    open(f, 'w').write(code)
    print(f"Patched {f}: deliver mouse events to popup window under cursor")
else:
    print(f"ERROR: Could not find target in {f}")
    sys.exit(1)
PYEOF
