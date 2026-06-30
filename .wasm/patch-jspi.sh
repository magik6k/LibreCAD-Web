#!/usr/bin/env bash
# Patch Emscripten's JSPI glue to fix two issues:
# 1. invoke_* (exception handling) imports are wrongly wrapped as Suspending
# 2. __wasm_call_ctors is not promisified but can reach Suspending imports
set -euo pipefail
JS_FILE="${1:?Usage: patch-jspi.sh <librecad.js>}"

# Fix 1: Only wrap qt_asyncify_* as Suspending, not invoke_*
# The pattern in Emscripten's generated JS is:
#   /^(qt_asyncify_suspend_js|qt_asyncify_resume_js|invoke_.*|__asyncjs__.*)$/
# We narrow it to only the asyncify functions:
sed -i 's|/\^(\qt_asyncify_suspend_js|qt_asyncify_resume_js|invoke_\.\*|__asyncjs__\.\*)\$/|/^(\qt_asyncify_suspend_js|qt_asyncify_resume_js)$/|g' "$JS_FILE" 2>/dev/null || true

# More robust: use python to find and replace the pattern
python3 - "$JS_FILE" << 'PYEOF'
import sys, re

f = sys.argv[1]
code = open(f).read()
orig = code

# Fix 1: Narrow the Suspending import pattern to only qt_asyncify_*
# The original pattern matches invoke_.* and __asyncjs__.* which are synchronous
old_patterns = [
    r'/\^(\qt_asyncify_suspend_js\|qt_asyncify_resume_js\|invoke_\.\*\|__asyncjs__\.\*)\$/',
    r'/\^(qt_asyncify_suspend_js\|qt_asyncify_resume_js\|invoke_\.\*\|__asyncjs__\.\*)\$/',
]
for pat in old_patterns:
    code = re.sub(pat, r'/^(qt_asyncify_suspend_js|qt_asyncify_resume_js)$/', code)

# Fix 2: Add __wasm_call_ctors to the promisified export pattern
# The original pattern is /^(main|__main_argc_argv)$/
code = code.replace(
    '/^(main|__main_argc_argv)$/',
    '/^(main|__main_argc_argv|__wasm_call_ctors)$/'
)

if code != orig:
    open(f, 'w').write(code)
    print(f"Patched {f}: fixed JSPI Suspending imports + promisified __wasm_call_ctors")
else:
    # Try alternate approach: the pattern might use different escaping
    # Look for the instrumentWasmImports function
    if 'invoke_' in code and 'Suspending' in code:
        # Replace the broader pattern with narrower one
        code2 = re.sub(
            r'(instrumentWasmImports.*?var\s+\w+\s*=\s*)/(\^.*?)invoke_\.\*(.*?\$/)',
            r'\1/^(qt_asyncify_suspend_js|qt_asyncify_resume_js)$/',
            code,
            flags=re.DOTALL
        )
        if code2 != code:
            # Also fix the export pattern
            code2 = code2.replace(
                '/^(main|__main_argc_argv)$/',
                '/^(main|__main_argc_argv|__wasm_call_ctors)$/'
            )
            open(f, 'w').write(code2)
            print(f"Patched {f} (alternate): fixed JSPI Suspending imports + promisified __wasm_call_ctors")
        else:
            print(f"WARNING: Could not find JSPI patterns to patch in {f}")
    else:
        print(f"WARNING: No invoke_/Suspending patterns found in {f}")
PYEOF
