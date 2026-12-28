#!/bin/bash
# build.sh <archive> [image]: an image from the archive heartwood-linux-x86_64.tar.gz of a release.
# Prints the version. Needs only Docker; nothing is compiled.
set -eu
archive=$1 image=${2:-heartwood}
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
mkdir "$work/heartwood"
tar -xzf "$archive" -C "$work/heartwood" --strip-components=1 --no-same-owner
version=$("$work/heartwood/heartwood" --version | cut -d' ' -f2)
cp "$here/Dockerfile" "$here/entrypoint.sh" "$here/healthcheck.sh" "$work/"
docker build --quiet --platform linux/amd64 --tag "$image" \
    --label org.opencontainers.image.title=Heartwood \
    --label org.opencontainers.image.description="One database for production work and reports, spoken to like PostgreSQL" \
    --label org.opencontainers.image.version="$version" \
    --label org.opencontainers.image.source=https://github.com/Devolorian/heartwood-releases \
    --label org.opencontainers.image.documentation=https://github.com/Devolorian/heartwood-releases#docker \
    "$work" >&2
echo "$version"
