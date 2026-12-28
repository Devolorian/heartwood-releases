# Heartwood in a container. The programs come from the archive of a release, see build.sh.
FROM gcr.io/distroless/cc-debian13 AS certificates

FROM debian:trixie-slim
# Servers of others, such as S3, are checked by these.
COPY --from=certificates /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/ca-certificates.crt
RUN groupadd --system --gid 5432 heartwood \
 && useradd --system --uid 5432 --gid 5432 --home-dir /var/lib/heartwood --shell /usr/sbin/nologin heartwood \
 && install -d -m 700 -o heartwood -g heartwood /var/lib/heartwood
COPY heartwood/heartwood heartwood/heartwood-* /usr/local/bin/
COPY heartwood/TERMS.txt heartwood/NOTICES.txt /usr/share/doc/heartwood/
COPY --chmod=755 entrypoint.sh healthcheck.sh /usr/local/lib/heartwood/
VOLUME /var/lib/heartwood
WORKDIR /var/lib/heartwood
EXPOSE 5432
STOPSIGNAL SIGTERM
HEALTHCHECK --interval=10s --timeout=5s --start-period=5m --start-interval=1s \
    CMD ["/usr/local/lib/heartwood/healthcheck.sh"]
ENTRYPOINT ["/usr/local/lib/heartwood/entrypoint.sh"]
