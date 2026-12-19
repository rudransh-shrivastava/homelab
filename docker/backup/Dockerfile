# pg_dump/psql must match the Paperless Postgres server major; bump together.
FROM postgres:18-alpine@sha256:ff64c9e3bdf8e2120107d3559de8db314e8305f7e38c5105903c6295876738ff

RUN apk add --no-cache \
        restic \
        rclone \
        jq \
        kubectl \
        mariadb-client \
        sqlite \
        git \
        rsync \
        curl \
        tzdata

COPY lib.sh /usr/local/lib/backup/lib.sh
