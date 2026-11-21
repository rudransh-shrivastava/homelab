.PHONY: restart restart-hard start stop cs2-build cs2-start cs2-stop cs2-logs grafana-export grafana-import backup-build backup-run backup-fetch

restart:
	docker compose restart

restart-hard:
	docker compose down
	docker compose up -d --build

start:
	docker compose up -d

stop:
	docker compose stop

cs2-build:
	docker compose build cs2-server

cs2-start:
	@test -f config/cs2/.env || (echo "Missing config/cs2/.env"; echo "Run: cp config/cs2/.env.example config/cs2/.env"; exit 1)
	docker compose up -d cs2-server

cs2-stop:
	docker compose stop cs2-server

cs2-logs:
	docker compose logs -f cs2-server

grafana-export:
	./scripts/grafana-dashboards.sh export

grafana-import:
	./scripts/grafana-dashboards.sh import

RESTIC_SNAPSHOT ?= latest

backup-build:
	docker compose build backup
	docker compose up -d backup

backup-run:
	docker compose exec backup /usr/local/bin/backup.sh

backup-fetch:
	docker compose run --rm --entrypoint /bin/sh backup-restore -c 'restic -r "$$RESTIC_REPOSITORY" restore $(RESTIC_SNAPSHOT) --target /restore'
