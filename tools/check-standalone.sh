#!/bin/sh
# Prove that a built app is a standalone binary.
#
# Phantom is a build-time package dependency: its modules are compiled into the
# executable. This script fails if that stops being true.
#
#   tools/check-standalone.sh <binary> [<binary>…]
#
# Per binary:
#   1. `ldd` resolves to system libraries only (C runtime, libm, ELF loader).
#   2. `readelf -d` NEEDED entries are system libraries only; no framework
#      shared object is linked.
#   3. The dynamic symbol table has no framework symbol, so no Phantom runtime
#      is loaded at start-up.
#
# Exit 0 when every check passes, 1 otherwise.
set -eu

if [ "$#" -lt 1 ]; then
    echo "usage: check-standalone.sh <binary> [<binary>…]" >&2
    exit 2
fi

status=0
fail() { echo "FAIL: $*"; status=1; }

for bin in "$@"; do
    if [ ! -f "$bin" ]; then
        fail "missing binary: $bin"
        continue
    fi
    echo "== $(basename "$bin")"

    if ldd "$bin" 2>&1 | grep -Eiq 'phantom'; then
        fail "$(basename "$bin") has a Phantom entry in ldd"
        ldd "$bin" 2>&1 | grep -Ei 'phantom' | sed 's/^/   /'
    fi
    ldd "$bin" 2>&1 | sed 's/^/   ldd: /'

    needed=$(readelf -d "$bin" 2>/dev/null | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p')
    if [ -z "$needed" ]; then
        fail "no NEEDED entries found — is this a static binary?"
    fi
    for lib in $needed; do
        echo "   NEEDED $lib"
        case "$lib" in
            *[Pp]hantom*)
                fail "$(basename "$bin") links a framework library: $lib"
                ;;
            libc.so.* | libm.so.* | libgcc_s.so.* | libpthread.so.* | libdl.so.* | librt.so.* | ld-linux* | ld64.so.*) ;;
            *)
                fail "$(basename "$bin") depends on a non-system library: $lib"
                ;;
        esac
    done

    if nm -D "$bin" 2>/dev/null | grep -Eiq 'phantom'; then
        fail "$(basename "$bin") has a dynamic framework symbol"
        nm -D "$bin" 2>/dev/null | grep -Ei 'phantom' | sed 's/^/   /'
    fi
done

if [ "$status" -eq 0 ]; then
    echo "STANDALONE_OK: system libraries only, no Phantom at runtime"
fi
exit "$status"
