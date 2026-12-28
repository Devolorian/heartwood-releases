#!/bin/bash
# test.sh [image]: what README.md promises about the image, step by step. Needs Docker and psql.
set -u
image=${1:-heartwood} n=hw-test-$$ port=${PORT:-7480} bad=0
work=$(mktemp -d)
end() { docker rm -fv $n $n-2 >/dev/null 2>&1; docker volume rm $n >/dev/null 2>&1
    docker run --rm -v "$work:/w" --entrypoint rm "$image" -rf /w/data; rm -rf "$work"; }
trap end EXIT
is() { if [ "$2" == "$3" ]; then echo "ok   $1"; else echo "BAD  $1: $2, expected $3"; bad=1; fi; }
run() { docker run -d --name $n -p 127.0.0.1:$port:5432 "$@" >/dev/null; }
again() { docker rm -fv $n >/dev/null; run "$@"; }
healthy() { for _ in $(seq 60); do
        [ "$(docker inspect -f '{{.State.Health.Status}}' $n)" == healthy ] && { echo yes; return; }
        [ "$(docker inspect -f '{{.State.Running}}' $n)" == true ] || break
        sleep 0.5
    done; echo no; docker logs $n >&2; }
q() { PGPASSWORD=$pw PGCONNECT_TIMEOUT=5 psql -h 127.0.0.1 -p $port -U postgres heartwood -XqAt -v ON_ERROR_STOP=1 -c "$1" 2>&1; }

# A password that the server makes.
run -v $n:/var/lib/heartwood "$image"
is "it is healthy" "$(healthy)" yes
pw=$(docker exec $n cat /var/lib/heartwood/password)
is "the made password" "$(q 'select 1')" 1
q "create table orders (id bigint primary key, city text, total numeric(12,2));
   insert into orders select g, 'c' || g % 7, g % 100 from generate_series(1, 300000) g" >/dev/null
sums=$(q "select city, count(*), sum(total) from orders group by city order by city")
is "a report" "$(wc -l <<<"$sums")" 7
is "the server is not root" "$(docker top $n | awk 'NR == 2 {print $1}')" 5432
is "nor can it become root" "$(docker exec $n sed -n 's/^CapEff:\t//p' /proc/1/status)" 0000000000000000

# Data outlive the container.
docker kill $n >/dev/null; docker start $n >/dev/null
is "healthy after a kill" "$(healthy)" yes
is "the same after a kill" "$(q "select city, count(*), sum(total) from orders group by city order by city")" "$sums"
t=$(date +%s%N); docker stop $n >/dev/null; t=$((($(date +%s%N) - t) / 1000000))
is "it stops when told, not by force" "$([ $t -lt 5000 ] && echo yes) $(docker inspect -f '{{.State.ExitCode}}' $n)" "yes 0"
again -v $n:/var/lib/heartwood --memory 512m "$image" --job-log-keep 1d
is "a new container, with an option" "$(healthy) $(q "select count(*) from orders")" "yes 300000"
q "create table big as select g as id, md5(g::text) as text from generate_series(1, 2000000) g" >/dev/null
is "a report larger than the memory of the container allows" \
    "$(q "select count(*) from (select text, count(*) from big group by text) x") $(docker inspect -f '{{.State.OOMKilled}} {{.RestartCount}}' $n)" "2000000 false 0"

# The other programs, inside the container of the server.
mcp='{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"t","version":"1"}}}
{"jsonrpc":"2.0","method":"notifications/initialized"}
{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"query","arguments":{"query":"select count(*) from orders"}}}'
is "MCP" "$( (echo "$mcp"; sleep 2) | docker exec -i -e PGPASSWORD="$pw" $n heartwood-mcp postgres://postgres@localhost/heartwood | grep -c 300000)" 1
printf 'create table public.t (id integer primary key, n text);\ncopy public.t (id, n) from stdin;\n1\tone\n2\ttwo\n\\.\n' > "$work/dump.sql"
docker cp -q "$work/dump.sql" $n:/tmp/dump.sql
echo "$pw" | docker exec -i $n heartwood-postgres load /tmp/dump.sql \
    --to postgres://postgres@localhost/heartwood --to-password-file /dev/stdin >"$work/load.log" 2>&1
is "a dump of PostgreSQL" "$(q "select string_agg(n, ',' order by id) from t")" one,two

if docker run --rm "$image" heartwood --help 2>&1 | grep -q -- --first-password; then  # not in 0.5.0
# A password of one's own, in a variable and in a file, with a folder of this machine.
pw="it's mine, 1"
again -e HEARTWOOD_PASSWORD="$pw" -v "$work/data:/var/lib/heartwood" "$image"
is "healthy with a folder" "$(healthy)" yes
is "my password" "$(q 'select 1')" 1
is "it is not in the log or in the arguments" "$( (docker logs $n; docker top $n; docker exec $n cat /proc/1/environ | tr '\0' '\n') 2>&1 | grep -cF "$pw")" 0
again -e HEARTWOOD_PASSWORD=other -v "$work/data:/var/lib/heartwood" "$image"
is "it counts only at the first start" "$(healthy) $(q 'select 1')" "yes 1"
echo from-a-file > "$work/pw"; pw=from-a-file
again -e HEARTWOOD_PASSWORD_FILE=/run/secrets/pw -v "$work/pw:/run/secrets/pw:ro" "$image"
is "a password from a file" "$(healthy) $(q 'select 1')" "yes 1"
again --user 5432:5432 --read-only --tmpfs /tmp -e HEARTWOOD_PASSWORD=$pw "$image"
is "never root, nothing written outside the data" "$(healthy) $(q 'select 1')" "yes 1"
fi

# The other programs and commands.
is "programs" "$(for p in heartwood heartwood-postgres heartwood-mongo heartwood-procedures heartwood-mcp; do docker run --rm "$image" $p --version; done | awk '{print $2}' | sort -u | wc -l)" 1
is "a command of the server" "$(docker run --rm "$image" copies /nowhere 2>&1 | grep -ci usage)" 0
head -c 24 /dev/urandom | base64 > "$work/key"; chmod 644 "$work/key"
docker run -d --name $n-2 -v "$work/key:/key:ro" "$image" vault /var/lib/heartwood 0.0.0.0:7000 --key /key >/dev/null
sleep 3; is "a vault for copies" "$(docker inspect -f '{{.State.Status}} {{.State.Health.Status}}' $n-2)" "running healthy"
[ $bad == 0 ] && echo "all is well"
exit $bad
