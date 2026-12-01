# backup

Restic snapshots of the opt-in `BACKUP_SERVICES` list, shipped to
`rclone:gdrive-shr:/backups/restic` daily at 04:30 (in-container cron).

Grafana is backed up as `grafana.db` only. Installed plugins are deliberately not
copied: they are large and can be reinstalled after a restore. Visum is backed up
as `visum.db`. Visum's `.env` holds `VISUM_ENCRYPTION_KEY`, which is required to
decrypt stored connection credentials; it is captured in `meta/env` like the
other secrets. ExcaliDash keeps its SQLite database, drawings, version history,
uploaded images, and generated signing secrets under `/app/prisma`; the whole
directory is backed up. Memos keeps its SQLite database and uploaded assets under
`/var/opt/memos`; the whole directory is backed up. AdGuard Home is backed up as
its `conf/` directory only: `AdGuardHome.yaml` holds the admin login, upstreams,
filter and client settings and rewrites, while `work/` is a query log, statistics
and downloaded lists that rebuild themselves.

## ExcaliDash data directory

ExcaliDash uses a host bind mount at `data/excalidash/backend`. The backend runs
as UID/GID `1001`, so create the directory with that owner before the first start:

```sh
sudo install -d -m 0750 -o 1001 -g 1001 data/excalidash/backend
```

## Grafana plugins

The backup restores `grafana.db`, but Grafana plugins are **not** backed up.
After restoring on a fresh host, reinstall each missing plugin with:

```sh
docker compose exec grafana grafana cli plugins install <plugin-id> <version>
```

For example:

```sh
docker compose exec grafana grafana cli plugins install victoriametrics-metrics-datasource 0.25.2
```

Use `docker compose exec grafana grafana cli plugins ls` to see what is already
installed, and restart Grafana after installing plugins:

```sh
docker compose restart grafana
```

## Restore on a fresh device

The backup contains the data and secrets needed to restore the services, except
access to itself: bring the `RESTIC_PASSWORD` (offline note) and a copy of
`rclone.conf` (`data/vaultwarden/rclone/rclone.conf` on the original host) by
hand. Grafana plugins are not in the backup; reinstall them after restoring if
your dashboards use them.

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
docker compose up -d vaultwarden firefly-iii paperless-ngx readeck calibre-web grafana visum excalidash memos
```

## Restore over a live host

Stop the services whose databases you are replacing. Restoring SQLite while the
application is running is unsafe.

```sh
docker compose stop grafana visum
make backup-fetch
docker compose run --rm backup-restore grafana visum
docker compose up -d grafana visum
```

`make backup-fetch` restores the whole snapshot under `data/backup/restore`.
Passing service names to `backup-restore` limits what is applied; omit them to
restore every service in `BACKUP_SERVICES`.

## Verify

```sh
docker compose run --rm --entrypoint /bin/sh backup-restore -c \
  "sqlite3 /live/vaultwarden/db.sqlite3 'select count(*) from ciphers'"

docker compose run --rm --entrypoint /bin/sh backup-restore -c \
  'mariadb -h firefly-iii-db -u firefly -p"$FIREFLY_DB_PASSWORD" firefly -e "select count(*) from transactions"'

docker compose run --rm --entrypoint /bin/sh backup-restore -c \
  "sqlite3 /live/grafana/grafana.db 'select count(*) from dashboard'"

docker compose run --rm --entrypoint /bin/sh backup-restore -c \
  "sqlite3 /live/visum/visum.db 'select count(*) from dashboards'"

docker compose run --rm --entrypoint /bin/sh backup-restore -c \
  "sqlite3 /live/excalidash/dev.db 'select count(*) from Drawing'"

docker compose run --rm --entrypoint /bin/sh backup-restore -c \
  "sqlite3 /live/memos/memos_prod.db 'select count(*) from memo'"
```

Non-zero counts mean the round trip worked. Teardown: `docker compose down`;
the test never wrote to the real repo.
