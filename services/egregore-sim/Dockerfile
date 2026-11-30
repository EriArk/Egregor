ARG API_IMAGE
FROM ${API_IMAGE}
USER root
COPY --chmod=0555 octofox-egregore /usr/local/bin/
COPY seed/ /opt/egregore/seed/
RUN mkdir -p /var/lib/egregore && chown 10001:10001 /var/lib/egregore
USER 10001:10001
ENV BIND_ADDR=127.0.0.1:8786 DATA_DIR=/opt/egregore/seed DATABASE_PATH=/var/lib/egregore/accounts.sqlite
ENTRYPOINT ["/usr/local/bin/octofox-egregore"]
