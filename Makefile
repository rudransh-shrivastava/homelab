restart:
	docker compose restart

restart-hard:
	docker compose down
	docker compose up -d --build

start:
	docker compose up -d

stop:
	docker compose stop
