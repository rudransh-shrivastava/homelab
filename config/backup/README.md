# backup

Restic snapshots of the opt-in `BACKUP_SERVICES` list, shipped to
`rclone:gdrive-shr:/backups/restic` daily at 04:30 (in-container cron).

## Restore on a fresh device

The backup contains everything except access to itself: bring the
`RESTIC_PASSWORD` (offline note) and a copy of `rclone.conf`
(`data/vaultwarden/rclone/rclone.conf` on the original host) by hand.

```sh
# 1. get the repo
git clone https://github.com/rudransh-shrivastava/self-host-config.git docker && cd docker

# 2. bootstrap: place the rclone config and the repo password
mkdir -p data/vaultwarden/rclone
cp /path/to/rclone.conf data/vaultwarden/rclone/rclone.conf
echo 'RESTIC_PASSWORD=<from your offline note>' > .env

# 3. build the image ONLY — never `make backup-build` here, that would
#    start the daily cron container and pollute the real repo with
#    snapshots of an empty machine
docker compose build backup

# 4. fetch the latest snapshot into ./data/backup/restore
make backup-fetch

# 5. every real secret comes back from inside the backup itself
cp data/backup/restore/backups/current/meta/env .env

# 6. start ONLY the databases first, so they initialize with the
#    restored passwords (with the minimal .env they'd init empty)
docker compose up -d firefly-iii-db paperless-ngx-db

# 7. apply everything — fresh box, nothing running to stop
docker compose run --rm backup-restore

# 8. start what you want to verify (skip caddy/cs2: no tailscale/ports here)
docker compose up -d vaultwarden firefly-iii paperless-ngx readeck calibre-web
```

## Verify

```sh
docker compose run --rm --entrypoint /bin/sh backup-restore -c \
  "sqlite3 /live/vaultwarden/db.sqlite3 'select count(*) from ciphers'"

docker compose run --rm --entrypoint /bin/sh backup-restore -c \
  'mariadb -h firefly-iii-db -u firefly -p"$FIREFLY_DB_PASSWORD" firefly -e "select count(*) from transactions"'
```

Non-zero counts mean the round trip worked. Teardown: `docker compose down`;
the test never wrote to the real repo.
