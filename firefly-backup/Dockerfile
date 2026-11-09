FROM alpine:latest

RUN apk add --no-cache mariadb-client rclone tar gzip

COPY backup.sh /usr/local/bin/backup.sh
COPY run.sh /usr/local/bin/run.sh
RUN chmod +x /usr/local/bin/backup.sh /usr/local/bin/run.sh

ENTRYPOINT ["/usr/local/bin/run.sh"]
