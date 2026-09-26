FROM alpine:3.20@sha256:d9e853e87e55526f6b2917df91a2115c36dd7c696a35be12163d44e6e2a4b6bc

RUN apk add --no-cache mariadb-client rclone tar gzip

COPY backup.sh /usr/local/bin/backup.sh
COPY run.sh /usr/local/bin/run.sh
RUN chmod +x /usr/local/bin/backup.sh /usr/local/bin/run.sh

ENTRYPOINT ["/usr/local/bin/run.sh"]
