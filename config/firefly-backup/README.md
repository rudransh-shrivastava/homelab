# Firefly III backup

Daily offsite backup of the Firefly III instance, pushed to Google Drive with rclone.

## What gets backed up

| File | Contents |
| --- | --- |
| `firefly-db-<STAMP>.sql.gz` | Full `mariadb-dump` of the `firefly` database (accounts, transactions, settings) |
| `firefly-upload-<STAMP>.tar.gz` | `./firefly-iii/upload` — attachments and PDFs |
| `config.env` | the repo `.env`, including `APP_KEY` (required to decrypt the database) |
| `docker-compose.yaml` | compose file matching that backup |

## Where

- **Remote:** `BitwardenBackup:/backups/FireflyIII/<STAMP>/` (Google Drive, via the existing rclone remote)
- **Local staging:** `./firefly-iii/backup/<STAMP>/`
- **Retention:** 30 days, both local and remote
- **Schedule:** runs once on container start, then every `BACKUP_INTERVAL` seconds (default `86400` = 24h)

The rclone config is mounted read-only from `./vaultwarden-rclone-data/rclone`. The Vaultwarden backup (`/BitwardenBackup`) is not touched.

## Restore

Replace `<STAMP>` with the backup folder name, e.g. `20260926-112016`.

### 1. Fetch the backup

```sh
STAMP=<STAMP>
mkdir -p restore
sudo rclone --config vaultwarden-rclone-data/rclone/rclone.conf \
    copy "BitwardenBackup:/backups/FireflyIII/${STAMP}" "restore/"
```

### 2. Stop the app and backup job

```sh
docker compose stop firefly-iii firefly-iii-backup
```

### 3. Restore config

Put the backed-up `.env` and compose file back in place (the `config.env` holds the original `APP_KEY`):

```sh
cp restore/config.env .env    # keep the backup's APP_KEY, or Firefly cannot decrypt its data
cp restore/docker-compose.yaml docker-compose.yaml
```

### 4. Start the database only

```sh
docker compose up -d firefly-iii-db
```

### 5. Import the database

```sh
source .env
gunzip -c "restore/firefly-db-${STAMP}.sql.gz" \
    | docker exec -i firefly-iii-db mariadb -u firefly -p"${FIREFLY_DB_PASSWORD}" firefly
```

### 6. Restore uploads

The archive contains an `upload/` prefix, so extract it into `./firefly-iii/`:

```sh
sudo tar -xzf "restore/firefly-upload-${STAMP}.tar.gz" -C firefly-iii
sudo chown -R 33:33 firefly-iii/upload
```

### 7. Start everything

```sh
docker compose up -d
```

### 8. Verify

- Log in and confirm accounts/transactions/attachments are present.
- Check the app logs: `docker compose logs -f firefly-iii`

## Manual / on-demand backup

```sh
docker exec firefly-iii-backup /usr/local/bin/backup.sh
```
