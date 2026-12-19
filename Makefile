.PHONY: restart restart-hard start stop cs2-build cs2-start cs2-stop cs2-restart cs2-status cs2-logs cs2-console cs2-down backup-build backup-create backup-fetch backup-snapshot-list backup-now clean-backup-jobs restore-adguardhome restore-calibre-web restore-excalidash restore-firefly-iii restore-memos restore-paperless restore-readeck restore-vaultwarden tf-apply-dns

CS2 = docker compose -f docker-compose.cs2.yaml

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
	$(CS2) build cs2-server

cs2-start:
	@test -f config/cs2/.env || (echo "Missing config/cs2/.env"; echo "Run: cp config/cs2/.env.example config/cs2/.env"; exit 1)
	$(CS2) up -d cs2-server

cs2-stop:
	$(CS2) stop cs2-server

cs2-restart:
	$(CS2) restart cs2-server

cs2-status:
	$(CS2) ps -a

cs2-logs:
	$(CS2) logs -f cs2-server

cs2-console:
	docker attach cs2-server

cs2-down:
	$(CS2) down

RESTIC_SNAPSHOT ?= latest

backup-build:
	docker compose build backup
	docker compose up -d backup

backup-create:
	docker compose exec backup /usr/local/bin/backup.sh

backup-fetch:
	docker compose run --rm --entrypoint /bin/sh backup-restore -c 'restic -r "$$RESTIC_REPOSITORY" restore $(RESTIC_SNAPSHOT) --target /restore'

backup-snapshot-list:
	docker compose run --rm --entrypoint restic backup snapshots

backup-now:
	@job=$$(kubectl -n backup create job --from=cronjob/homelab-backup "homelab-backup-manual-$$(date +%s)" -o name) || exit $$?; \
	job=$${job#*/}; \
	echo "backup: created backup/$$job"; \
	kubectl -n backup logs -f -l "job-name=$$job" --pod-running-timeout=5m --tail=-1

clean-backup-jobs:
	@jobs=$$(kubectl get jobs -A -l app.kubernetes.io/name=homelab-backup \
		-o jsonpath='{range .items[*]}{.metadata.namespace}/{.metadata.name}{"\t"}{.status.active}{"\t"}{.status.succeeded}{"\t"}{.status.failed}{"\n"}{end}' \
		| awk -F '\t' '($$2=="" || $$2=="0") && (($$3+0)>=1 || ($$4+0)>=1) { print $$1 }'); \
	if [ -z "$$jobs" ]; then \
		echo "cleanup: no completed jobs"; \
		exit 0; \
	fi; \
	echo "cleanup: deleting completed jobs:"; \
	printf '%s\n' "$$jobs"; \
	printf '%s\n' "$$jobs" | while IFS=/ read -r ns name; do \
		kubectl -n "$$ns" delete job "$$name" --ignore-not-found; \
	done

RESTORE_REPO ?= legacy
RESTORE_SNAPSHOT ?= latest

restore-adguardhome:
	@RESTORE_APP=adguardhome RESTORE_NAMESPACE=adguardhome \
		RESTORE_REPO=$(RESTORE_REPO) RESTORE_SNAPSHOT=$(RESTORE_SNAPSHOT) \
		YES="$(YES)" sh manifests/backup/restore/restore.sh

restore-calibre-web:
	@RESTORE_APP=calibre-web RESTORE_NAMESPACE=calibre-web \
		RESTORE_REPO=$(RESTORE_REPO) RESTORE_SNAPSHOT=$(RESTORE_SNAPSHOT) \
		YES="$(YES)" sh manifests/backup/restore/restore.sh

restore-excalidash:
	@RESTORE_APP=excalidash RESTORE_NAMESPACE=excalidash \
		RESTORE_REPO=$(RESTORE_REPO) RESTORE_SNAPSHOT=$(RESTORE_SNAPSHOT) \
		YES="$(YES)" sh manifests/backup/restore/restore.sh

restore-firefly-iii:
	@RESTORE_APP=firefly-iii RESTORE_NAMESPACE=firefly-iii \
		RESTORE_REPO=$(RESTORE_REPO) RESTORE_SNAPSHOT=$(RESTORE_SNAPSHOT) \
		YES="$(YES)" sh manifests/backup/restore/restore.sh

restore-memos:
	@RESTORE_APP=memos RESTORE_NAMESPACE=memos \
		RESTORE_REPO=$(RESTORE_REPO) RESTORE_SNAPSHOT=$(RESTORE_SNAPSHOT) \
		YES="$(YES)" sh manifests/backup/restore/restore.sh

restore-paperless:
	@RESTORE_APP=paperless RESTORE_NAMESPACE=paperless \
		RESTORE_REPO=$(RESTORE_REPO) RESTORE_SNAPSHOT=$(RESTORE_SNAPSHOT) \
		YES="$(YES)" sh manifests/backup/restore/restore.sh

restore-readeck:
	@RESTORE_APP=readeck RESTORE_NAMESPACE=readeck \
		RESTORE_REPO=$(RESTORE_REPO) RESTORE_SNAPSHOT=$(RESTORE_SNAPSHOT) \
		YES="$(YES)" sh manifests/backup/restore/restore.sh

restore-vaultwarden:
	@RESTORE_APP=vaultwarden RESTORE_NAMESPACE=vaultwarden \
		RESTORE_REPO=$(RESTORE_REPO) RESTORE_SNAPSHOT=$(RESTORE_SNAPSHOT) \
		YES="$(YES)" sh manifests/backup/restore/restore.sh

tf-apply-dns:
	CLOUDFLARE_API_TOKEN="$$(vaultwarden-cli --allow-plaintext-json get "Cloudflare-DNS-API" | jq -r .password)" oci-run terraform -chdir=infra/dns apply
