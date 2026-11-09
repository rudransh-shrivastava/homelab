.PHONY: restart restart-hard start stop grafana-export grafana-import

restart:
	docker compose restart

restart-hard:
	docker compose down
	docker compose up -d --build

start:
	docker compose up -d

stop:
	docker compose stop

grafana-export:
	./scripts/grafana-dashboards.sh export

grafana-import:
	./scripts/grafana-dashboards.sh import
