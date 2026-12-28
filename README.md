# Heartwood

One database for production work and reports. Programs talk to it as to PostgreSQL.

**[Download the latest version for Linux](https://github.com/Devolorian/heartwood-releases/releases/latest/download/heartwood-linux-x86_64.tar.gz)**
(64-bit Intel or AMD, glibc 2.28 or newer: Debian 10, Ubuntu 20.04, RHEL 8 and anything later)

    curl -LO https://github.com/Devolorian/heartwood-releases/releases/latest/download/heartwood-linux-x86_64.tar.gz
    curl -LO https://github.com/Devolorian/heartwood-releases/releases/latest/download/heartwood-linux-x86_64.tar.gz.sha256
    sha256sum -c heartwood-linux-x86_64.tar.gz.sha256
    tar -xzf heartwood-linux-x86_64.tar.gz
    cd heartwood-*-linux-x86_64
    ./heartwood ./data

`README.md` in the archive says how to go on, `TERMS.txt` has the terms of use. This is an early
version: do not keep data in it of which you have no other copy.

## Docker

    docker run -d --name heartwood -p 127.0.0.1:5432:5432 -v heartwood:/var/lib/heartwood \
        -e HEARTWOOD_PASSWORD='choose one' ghcr.io/devolorian/heartwood
    PGPASSWORD='choose one' psql -h 127.0.0.1 -U postgres heartwood

Or with [compose.yaml](docker/compose.yaml): `HEARTWOOD_PASSWORD='choose one' docker compose up -d`.
The image is for 64-bit Intel and AMD. It has a tag for each version, such as `:0.5.1`, and `:latest`.

* **Password.** `HEARTWOOD_PASSWORD`, or a file named by `HEARTWOOD_PASSWORD_FILE` (for secrets), is the
  password of the user `postgres` and counts only at the first start. Without it the server makes one:
  `docker exec heartwood cat /var/lib/heartwood/password`. Later: `alter user postgres password '...'`.
* **Encryption.** For the server every program outside its container is on another machine, so it has to
  connect encrypted: `sslmode=require`. `psql` does so by itself, some drivers have to be told, such as
  `ssl: { rejectUnauthorized: false }` in Node.js.
* **Data** are in the volume `/var/lib/heartwood`. Without `-v` they are hard to find again after the container
  is removed. A folder of the machine works, too, and will belong to the user 5432.
* **Options** of the server go after the name of the image: `... ghcr.io/devolorian/heartwood --memory 8GB`.
  All of them: `docker run --rm ghcr.io/devolorian/heartwood heartwood --help`. With `docker run --memory`
  the database takes 3/4 of that.
* **Copies.** `-v /another/disk/heartwood:/copies` and the option `--backup /copies`; first
  `sudo chown 5432:5432 /another/disk/heartwood`.
* **Other programs** run inside the container of the server. To load what `pg_dump` wrote as SQL:

      docker cp dump.sql heartwood:/tmp/dump.sql
      echo 'choose one' | docker exec -i heartwood heartwood-postgres load /tmp/dump.sql \
          --to postgres://postgres@localhost/heartwood --to-password-file /dev/stdin

  The command of the MCP server for AI assistants is
  `docker exec -i -e PGPASSWORD='choose one' heartwood heartwood-mcp postgres://postgres@localhost/heartwood`.
* **A newer version.** `docker pull ghcr.io/devolorian/heartwood`, `docker rm -f heartwood`, and the first command again.
  An older version may be unable to open the data after that, so make a copy of the volume first.

The source code is not here. Errors and questions go to [Issues](https://github.com/Devolorian/heartwood-releases/issues).
