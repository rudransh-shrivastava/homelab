# CS2 ARM64 server

Vendored from [ayayrom/CS2-Server-ARM-Docker](https://github.com/ayayrom/CS2-Server-ARM-Docker)
at commit `34d4a834a2a8868a29a67469eaa664e5cbba57e7` (`main`, 2026-06-18).

This is not a native ARM build: FEX-Emu translates the x86-64 SteamCMD/CS2
binaries at runtime. The included `Dockerfile` is compiled for this host's
Neoverse-N1 CPU. Use `Dockerfile.generic` if the stack ever moves to a
different ARM64 CPU.

Upstream is MIT licensed; see `LICENSE`.

## First-time setup

```bash
cp config/cs2/.env.example config/cs2/.env
# edit config/cs2/.env; add STEAM_GAMESERVER_API if you want public listing

make cs2-start     # builds the image on first run, then downloads FEX + CS2
make cs2-logs      # follow SteamCMD / server output
```

`make cs2-start` builds automatically when the image doesn't exist. If you
want the slow FEX compile to happen separately from the first server start,
run `make cs2-build` first. It is also needed after changing `Dockerfile` or
`init-server.sh`, because `cs2-start` does not rebuild an existing image.

The first start downloads the ~1 GB FEX rootfs and roughly 70 GB of CS2
files, so expect it to take a while. Game data persists in `data/cs2` and
the FEX rootfs in `data/cs2-fex`.

Stop the server without deleting anything:

```bash
make cs2-stop
```

CS2 is its own Compose project (`docker-compose.cs2.yaml` at the repo root),
separate from the 24/7 stack in `docker-compose.yaml`:

- `make start`, `make stop`, `make restart` and `make restart-hard` never
  touch the game server.
- `make cs2-*` never touches the rest of the stack.
- `restart: "no"` is set, so the server does not come back on reboot or after
  an OOM kill. Run `make cs2-start` when you want it again.

`make cs2-status` shows the container even while stopped, and `make cs2-down`
removes it entirely (data in `data/cs2` is untouched).

If you change `Dockerfile` or `init-server.sh`, rebuild with `make cs2-build`
first: `make restart-hard` does not rebuild CS2, and `cs2-start` does not
rebuild an existing image.

## Ports

Expose `27015/udp` and `27015/tcp` in the Oracle security group/security list
if you want public play. Docker publishes these on `0.0.0.0` and bypasses UFW.

## Console

```bash
make cs2-console
```

Detach with `Ctrl+P`, then `Ctrl+Q`. Do not use `Ctrl+C`; that stops the
server.

## Player password

The Steam GSLT is not a player password. After the first install, set a join
password in:

```
data/cs2/game/csgo/cfg/server.cfg
```

For example:

```cfg
sv_password "your-password"
```

Then restart with `make cs2-restart` (or `make cs2-stop` followed by
`make cs2-start`).

## Notes

- `ALWAYS_UPDATE_ON_START=true` checks the Steam build ID on each start. If
  SteamCMD fails during an update, the upstream script may wipe `game` and
  `steamapps` and re-download the full ~70 GB.
- Mods are disabled. Manually added Metamod/CounterStrikeSharp files will be
  removed on the next start unless `ENABLE_MODDING=true`.
- Upstream pins FEX-2605. If CS2 crashes after a game update, try a newer FEX
  tag in `Dockerfile` (the upstream WIP branch uses FEX-2609.1).
