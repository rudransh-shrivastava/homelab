.PHONY: backup-now clean-backup-jobs restore-adguardhome restore-calibre-web restore-excalidash restore-firefly-iii restore-memos restore-paperless restore-pocket-id restore-readeck restore-vaultwarden restore-visum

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

restore-pocket-id:
	@RESTORE_APP=pocket-id RESTORE_NAMESPACE=pocket-id \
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

restore-visum:
	@RESTORE_APP=visum RESTORE_NAMESPACE=visum \
		RESTORE_REPO=$(RESTORE_REPO) RESTORE_SNAPSHOT=$(RESTORE_SNAPSHOT) \
		YES="$(YES)" sh manifests/backup/restore/restore.sh
