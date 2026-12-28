#!/bin/bash
# Starts Heartwood. What `docker run` gets after the name of the image is
#   nothing, or options of the server         the database in /var/lib/heartwood
#   standby, vault, copies, restore, ...      that command of `heartwood`
#   anything else                             a program, such as heartwood-postgres or bash
set -eu
data=/var/lib/heartwood first=/tmp/heartwood-first-password

case ${1:-} in
    '' | -*) server=1; set -- heartwood "$data" 0.0.0.0:5432 "$@" ;;
    standby) server=1; set -- heartwood "$@" ;;
    vault | copies | restore | take-over | witness) set -- heartwood "$@" ;;
esac

# The password for the first start: HEARTWOOD_PASSWORD, or a file named by HEARTWOOD_PASSWORD_FILE.
if [ -n "${HEARTWOOD_PASSWORD:-}" ] && [ -n "${HEARTWOOD_PASSWORD_FILE:-}" ]; then
    echo "set HEARTWOOD_PASSWORD or HEARTWOOD_PASSWORD_FILE, not both" >&2; exit 1
fi
password=${HEARTWOOD_PASSWORD:-}
if [ -n "${HEARTWOOD_PASSWORD_FILE:-}" ]; then password=$(cat "$HEARTWOOD_PASSWORD_FILE"); fi
unset HEARTWOOD_PASSWORD HEARTWOOD_PASSWORD_FILE
if [ -n "$password" ] && [ -n "${server:-}" ]; then
    rm -f "$first"
    (umask 077; printf '%s\n' "$password" > "$first")
    if [ "$(id -u)" = 0 ]; then chown heartwood:heartwood "$first"; fi
    set -- "$@" --first-password "$first"
fi
unset password

[ "$(id -u)" = 0 ] || exec "$@"
# A folder of the machine (`-v /my/folder:/var/lib/heartwood`) belongs to somebody else at first.
if [ "$(stat -c %u "$data")" != 5432 ]; then chown -R heartwood:heartwood "$data"; fi
export HOME=$data
exec setpriv --reuid=heartwood --regid=heartwood --init-groups "$@"
