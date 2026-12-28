#!/bin/bash
# Does the database answer? It takes connections before it is ready, but answers only then:
# to the question of PostgreSQL's protocol whether it can encrypt, with one letter.
command=$(tr '\0' ' ' < /proc/1/cmdline)
case $command in
    *' vault '* | *' witness '*) exit 0 ;;  # they speak a protocol of their own
esac
exec 3<>/dev/tcp/127.0.0.1/5432 || exit 1
printf '\0\0\0\010\004\322\026\057' >&3
IFS= read -r -t 4 -N 1 answer <&3
[ "$answer" = S ] || [ "$answer" = N ]
