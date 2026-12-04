# Mini PC (home server)

What runs on the home mini PC, where it lives and how to change it. The scripts
themselves are in `minipc/` (see `minipc/README.md`). Written 2026-12-04 from the
live machine; check `systemctl`, `docker ps` and the Caddyfile before relying on a
port or path.

This repo is public: no secrets, tokens or passwords here, only where things are.

## Access and root steps

- `ssh minipc@192.168.0.226`, key auth from the Windows PC. Arch Linux, Ryzen 7 7840HS.
- `minipc` needs a password for sudo, and agents never type it. For a root step, put
  the commands in a script in the home folder, check it (`bash -n`, a dry run on a
  copy), then run it in a terminal tab the user can see:
  `ssh -t minipc@192.168.0.226 "sudo bash ~/<dir>/<script>.sh"`. Keep that line short:
  in the Windows terminal a wrapped line breaks the command.
- Back up any file under `/etc` before changing it (`<file>.bak-<date>-<what>`).
- Folders handed to `minipc` so agents can update them without sudo:
  `/srv/foarte-surse`, `/opt/homepage/config`.

## How traffic gets in

- Every `*.foarte.top` host is a site block in `/etc/caddy/Caddyfile`; Cloudflare is in
  front. `cloudflared` (tunnel), `cloudflare-ddns.timer` (keeps the A records on the
  current IP) and `cf-origin-guard.timer` (inbound 443 only from Cloudflare and the LAN).
- Private pages go through Authelia (`auth.foarte.top`, `authelia.service`, port 9091)
  with `forward_auth` in Caddy.
- Caddy change: back up, edit, `caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile`
  as root, then `systemctl reload caddy`. Validation as `minipc` fails on the log files;
  `caddy adapt --config <copy> --adapter caddyfile` works as `minipc` for a dry run.
- The access policy for AI agents is served at `https://foarte.top/llms.txt` and enforced
  by the `ai_agent_gate` snippet: plain `curl` is fine, AI crawler user agents need
  identification headers.

## Network exposure (IPv4 and IPv6)

The mini PC has a public IPv6 address (SLAAC on `wlp4s0`) as well as its LAN IPv4 one. Over
IPv4 it sits behind the router's NAT, so a port only reaches the internet through Cloudflare and
Caddy. Over IPv6 there is no NAT: a service listening on all interfaces is reachable from the
internet on that address unless something blocks it. The router's IPv6 firewall is not known to
block it.

- **Inbound IPv6 is blocked** by `ipv6-inbound-block.service` (since 2026-12-04): its own nft table
  `ip6 minipc_ipv6_block`, rules in `/etc/minipc/ipv6-inbound-block.nft`. It is stateless: it drops
  incoming TCP connection attempts (SYN without ACK) and all incoming UDP except replies from DNS,
  NTP and HTTPS/QUIC and DHCPv6 from the router, so outgoing IPv6 keeps working. Loopback, ICMPv6
  and the Docker bridges are allowed; IPv4 is untouched. Off: `sudo systemctl stop ipv6-inbound-block`;
  drop counters: `sudo nft list table ip6 minipc_ipv6_block`. To test a change without sudo, load it
  in a private namespace: `unshare -rn nft -f <file>`. Source, installer and that test are in
  `minipc/ipv6-block/` (install: copy the folder to `~/ipv6-block`, then `sudo bash ~/ipv6-block/install.sh`).
- **Stateless on purpose**: the first version used `ct state` and failed to load because pacman had
  updated `linux` without a reboot, and the running kernel could not load `nft_ct`. After a kernel
  update, reboot before relying on any module that is not loaded yet (`uname -r` against
  `ls /usr/lib/modules`).
- **Why**: until then about 18 services listened on all interfaces with no host firewall. One of
  them, New Songs on 0.0.0.0:3001, served the whole app with no login, skipping the Authelia gate
  that `foarte.top/s/new-songs` has. Whether anyone reached it over IPv6 is not known: New Songs
  does not log requests, and Caddy never sees direct connections.
- **Rules for a new or changed service:**
  1. Bind to `127.0.0.1` and publish it through Caddy, with `forward_auth` to Authelia when it is
     private. For Docker, publish as `127.0.0.1:<port>:<port>`, never `<port>:<port>`.
  2. Bind to all interfaces (`0.0.0.0`, `*`, `[::]`) only when LAN clients need the port directly,
     and then the service needs its own login. Treat such a port as public on IPv6.
  3. Never rely on the IPv6 block as the only protection, and never remove it while a service
     without a login listens on all interfaces.
  4. After deploying, check `ss -ltnp` for the new port and confirm what answers without a login.
  5. When adding a firewall, open IPv6 only for what needs it (for example 443 from Cloudflare,
     as `cf-origin-guard` does for IPv4 and IPv6), never the whole host.
- Services that still listen on all interfaces (LAN only now): Jellyfin 8096, New Songs 3001,
  slskd 5030, Seerr 5055, Bazarr 6767, Radarr 7878, Spoolman 7912, qBittorrent 8085, Trawl 8191,
  Syncthing 8384, Sonarr 8989, Authelia 9091, Jackett 9117, Hermes 9119, Prowlarr 9696, the
  dashboard 3000. New Songs, Spoolman, Trawl and the dashboard have no login of their own.

## Public web

| Address | What | Runs as | Local port | Code / files |
|---|---|---|---|---|
| `foarte.top/` | homepage | Caddy static | | repo `minipc-homepage` → `/srv/foarte-home/public` |
| `foarte.top/me` | private launcher (Authelia) | Caddy static | | same repo, `private/` → `/srv/foarte-home/private` |
| `foarte.top/surse`, `/surse/<video>` | sources for the YouTube videos | Caddy static | | same repo, `surse/` → `/srv/foarte-surse` (owned by `minipc`) |
| `foarte.top/cv` | CV | Caddy static | | repo `cv-site` → `/srv/foarte-cv` |
| `foarte.top/chess/` | chess coach (own logins) | `chess-coach.service` | 9120 | `/opt/chess-coach`, repo `~/services/chess` |
| `foarte.top/s/new-songs` | new releases tracker (Authelia) | `new-songs.service` | 3001 | `/opt/new-songs`, repo `~/services/new-songs-finder` |
| `foarte.top/s/ai-router/` | Vama, AI provider router (Authelia; `/v1` uses API keys) | `ai-router.service` | 8099, health 8098 `/healthz` | repo `~/services/vama` |
| `foarte.top/s/kelner` | file sharing with expiring links | `kelner.service` | 9111 | `/opt/kelner`, data `/var/lib/kelner` |
| `foarte.top/s/hermes` | Hermes agent dashboard | user `hermes-dashboard.service` | 9119 | `~/.hermes` |
| `foarte.top/s/microbin` | pastebin | container `microbin` | 8083 | |
| `trap.foarte.top` | Romanian rap lyric game | `trap-foarte-top.service` | 8123 | `/opt/trap`, repo `~/services/trap-repo` |
| `jocuri.foarte.top` | party games | user `jocuri-foarte-top.service` | 3031 | `/opt/jocuri`, repo `~/services/jocuri-foarte-top`, deploy `minipc/bin/jocuri-deploy` |
| `7.foarte.top` | Șeptica card game | `septica.service` | 8127 | `/opt/septica`, source `~/septica` (its `DEPLOY.md`) |
| `stonks.foarte.top` | stonks (Authelia except public paths) | `stonks-web.service` + container `stonks-db` | 8740 | `/opt/stonks`; user timers `stonks-frequent`, `stonks-weekly` |
| `lol.foarte.top` | LoL coach API (no page at `/`) | `lol-coach-server.service` | 8787 | `/opt/lol-coach` |
| `notes.foarte.top` | SilverBullet notes | container `silverbullet` | 3020 | `~/services/silverbullet` |
| `calendar.foarte.top` | RustiCal (CalDAV) | container `rustical` | 4000 | `~/services/rustical`; user timer `cal-reminders` pushes due events to ntfy |
| `ntfy.foarte.top` | push notifications | container `ntfy` | 2586 | `minipc/bin/ntfy-push` |
| `uptime.foarte.top` | Uptime Kuma (Authelia) | container `uptime-kuma` | 3030 | |
| `mail.foarte.top`, `webmail.foarte.top` | Stalwart admin, SnappyMail (Authelia) | containers `stalwart`, `webmail`, started by `stalwart-mail.service` | 8080, 8081 | `~/services/stalwart`; `mail-ingest.service` takes mail from a Cloudflare Email Worker |
| `jellyfin.foarte.top` | Jellyfin | container `jellyfin` | 8096 | |
| `seerr.foarte.top` | requests | `seerr.service` | 5055 | |
| `qbt.foarte.top` | qBittorrent | `qbittorrent-nox@minipc.service` | 8085 | |
| `m.foarte.top/sonarr`, `/radarr` | Sonarr, Radarr (Authelia) | `sonarr.service`, `radarr.service` | 8989, 7878 | data in `/var/lib/<app>` |

## LAN only

| Service | Runs as | Port | Notes |
|---|---|---|---|
| Dashboard ("Media Hub", gethomepage) | container `homepage` | 3000 | config `/opt/homepage/config` (owned by `minipc`, `services.yaml` is 0600). It reloads on save. The Jellyfin widget needs `version: 2` on Jellyfin 10.11 and later |
| Prowlarr | `prowlarr.service` | 9696 | apps: Sonarr, Radarr |
| Bazarr | `bazarr.service` | 6767 | |
| Jackett | `jackett.service` | 9117 | |
| Profilarr | `profilarr.service` | | |
| Cleanuparr | `cleanuparr.service` | 11011 | data in `/usr/lib/cleanuparr/config` |
| FlareSolverr | container `flaresolverr` | 8194 | |
| Trawl (1337x gateway) | containers `trawl`, `trawl-redis` | 8191 | |
| slskd (Soulseek) | `slskd.service` | 5030 | |
| Syncthing | `syncthing@minipc.service` | 8384 | |
| Spoolman (3D printer filament) | container `spoolman` | 7912 | `minipc/services/spoolman/run.sh` |
| opencode2api | user `opencode2api.service` | 18080 (loopback) | `~/services/opencode2api` |
| Ryot | containers `ryot`, `ryot-db` | 8000 (loopback) | no public address yet; see `minipc/README.md` |
| Glances (host stats for the dashboard) | container `glances` | 61208 (loopback) | |
| Hermes gateway, signal-cli | user `hermes-gateway.service`, `signal-cli-daemon.service` (+ restart timer) | | Hermes Signal channel |

## Media automation

- Library: `/media/Movies`, `/media/Series`, `/media/Anime`, `/media/Music`, downloads in `/media/downloads`.
- Timers: `watched-delete.timer` (user; rules via `watched-delete list`), `watched-unmonitor.timer`
  (system; unmonitors watched episodes in Sonarr), `jellyfin-transcode-clean.timer` (user).

## Removed

Uninstalled on 2026-12-04. Their data is archived in `~/backup`; delete the archives once nobody
misses them.

- **Lidarr**: package `lidarr-plugins-bin`, its `m.foarte.top/lidarr` route, its Prowlarr link and its
  dashboard and launcher entries. Data in `lidarr-data-2026-12-04.tar.zst`; `/media/Music` untouched.
- **T3 Code**: user unit `t3code.service` and `~/.t3`. User data and projects in
  `t3code-2026-12-04.tar.zst`. The Android SDK in `~/Android`, set up for it, is still there.
- **OmniRoute**: container, both images and the `omniroute-data` volume. Data in
  `omniroute-data-2026-12-04.tar.gz`. `~/.hermes/config.yaml` still lists it as an extra provider
  (nothing uses it by default).

## Git on the mini PC

- Service repos are cloned in `~/services/<name>`; ai-stuff in `~/ai-stuff`.
- GitHub logins go through `gh` (`gh auth setup-git` is the credential helper). Never put a
  token in a remote URL: `git remote -v` prints it in full, into logs and agent transcripts.

## Backups

`stack-backup.sh` (see `minipc/README.md`) collects configs, secrets, databases and state
into `~/backup/stack-migration`; run it over `ssh -t` because some groups need sudo.
