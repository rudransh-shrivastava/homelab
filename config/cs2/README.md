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

`make start` / `make stop` operate on the whole stack and include CS2. Use
`make cs2-start` / `make cs2-stop` when you only want to control the game
server.

## Ports

Expose `27015/udp` and `27015/tcp` in the Oracle security group/security list
if you want public play. Docker publishes these on `0.0.0.0` and bypasses UFW.

## Console

```bash
docker attach cs2-server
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

Then restart with `docker compose restart cs2-server` (or `make cs2-stop`
followed by `make cs2-start`).

## Notes

- `ALWAYS_UPDATE_ON_START=true` checks the Steam build ID on each start. If
  SteamCMD fails during an update, the upstream script may wipe `game` and
  `steamapps` and re-download the full ~70 GB.
- Mods are disabled. Manually added Metamod/CounterStrikeSharp files will be
  removed on the next start unless `ENABLE_MODDING=true`.
- Upstream pins FEX-2605. If CS2 crashes after a game update, try a newer FEX
  tag in `Dockerfile` (the upstream WIP branch uses FEX-2609.1).
