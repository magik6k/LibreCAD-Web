#!/usr/bin/env bash
# Patch Emscripten's JSPI glue to fix two issues:
# 1. invoke_* (exception handling) imports are wrongly wrapped as Suspending
# 2. __wasm_call_ctors is not promisified but can reach Suspending imports
set -euo pipefail
JS_FILE="${1:?Usage: patch-jspi.sh <librecad.js>}"

python3 - "$JS_FILE" << 'PYEOF'
import sys

f = sys.argv[1]
code = open(f).read()
orig = code

# Fix 1: Narrow the Suspending import pattern.
# Emscripten generates a regex that matches invoke_.* and __asyncjs__.* as
# Suspending imports, but those are synchronous exception-handling wrappers.
# Only qt_asyncify_suspend_js and qt_asyncify_resume_js should be Suspending.
#
# The pattern in the JS looks like:
#   /^(qt_asyncify_suspend_js|qt_asyncify_resume_js|invoke_.*|__asyncjs__.*)$/
# Replace with:
#   /^(qt_asyncify_suspend_js|qt_asyncify_resume_js)$/

old_import = "qt_asyncify_suspend_js|qt_asyncify_resume_js|invoke_.*|__asyncjs__.*"
new_import = "qt_asyncify_suspend_js|qt_asyncify_resume_js"

if old_import in code:
    code = code.replace(old_import, new_import)
    print("Patched: narrowed Suspending import pattern (removed invoke_.* and __asyncjs__.*)")
else:
    print("WARNING: Could not find Suspending import pattern to narrow")

# Fix 2: Promisify ALL exports, not just main/__main_argc_argv.
# In JSPI mode, any export that can transitively reach a Suspending import
# (qt_asyncify_suspend_js) must be wrapped with WebAssembly.promising().
# Since Qt's event loop dispatches through many exports, promisify all.
#
# The original pattern is /^(main|__main_argc_argv)$/
# Replace with /^.*$/ to match all exports.

old_export = "main|__main_argc_argv)"
new_export = "[\\s\\S]*)"  # matches any export name

if old_export in code:
    code = code.replace(old_export, new_export)
    print("Patched: promisified ALL exports (was: only main/__main_argc_argv)")
else:
    print("WARNING: Could not find export pattern to extend")

if code != orig:
    open(f, 'w').write(code)
    print(f"Done: patched {f}")
else:
    print(f"WARNING: No changes made to {f}")
PYEOF
