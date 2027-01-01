#!/usr/bin/env bash
# Run in a new dbus-run-session with no desktop accessibility broker.
set -euo pipefail
export AT_SPI_BUS_ADDRESS="${DBUS_SESSION_BUS_ADDRESS:?private session required}"
"${VEIN_REGISTRYD:-/usr/libexec/at-spi2-registryd}" &
pid=$!
trap 'kill "$pid" 2>/dev/null || true; wait "$pid" || true' EXIT
for i in {1..100}; do
    kill -0 "$pid"
    if dbus-send --session --print-reply --dest=org.freedesktop.DBus /org/freedesktop/DBus \
        org.freedesktop.DBus.NameHasOwner string:org.a11y.atspi.Registry | grep -q 'boolean true'; then
        "$1" --registry
        exit 0
    fi
    sleep .05
done
exit 1
