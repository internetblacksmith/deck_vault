# Deploying Deck Vault with Docker

This guide runs the production build of the Vault app on one machine (a home server, a NAS, a VPS) with Docker Compose. For a development setup with live code reloading, see [DOCKER_SETUP.md](./DOCKER_SETUP.md).

## What runs

`docker-compose.prod.yml` starts three containers:

| Service   | What it does                                                       |
|-----------|--------------------------------------------------------------------|
| `vault`   | The Rails app in production mode, served by Thruster and Puma      |
| `sidekiq` | Background jobs: set downloads, card image downloads, live updates |
| `redis`   | Job queue and Action Cable messages                                |

Data lives in two Docker volumes: `deck-vault_storage` (the SQLite database and card images) and `deck-vault_redis`.

## Requirements

- Docker Engine with the Compose plugin (`docker compose version` works)
- `make` and `openssl`

## First start

```bash
git clone https://github.com/internetblacksmith/deck_vault.git
cd deck_vault
make prod-setup   # creates .env.production and prints the sign-up token
make prod-up      # builds the image and starts the stack
```

Open `http://<host>:3000` and create your account. The form asks for the sign-up token that `make prod-setup` printed (it is `DECK_VAULT_SIGN_UP_TOKEN` in `.env.production`), so nobody else on the network can take the account first. Sign up closes as soon as the first account exists.

The first build takes a few minutes. The `vault` container creates and migrates the database every time it starts.

## Configuration

All settings are in `.env.production` (ignored by git, readable only by you). `.env.production.example` documents each one.

| Variable                   | Required | Purpose                                                                                   |
|----------------------------|----------|-------------------------------------------------------------------------------------------|
| `SECRET_KEY_BASE`          | Yes      | Signs sessions and encrypts API keys saved on the Settings page. Set by `make prod-setup` |
| `DECK_VAULT_PORT`          | No       | Host port for the app. Default `3000`                                                     |
| `DECK_VAULT_BIND`          | No       | Host address the port listens on. Default: every address                                  |
| `DECK_VAULT_API_TOKEN`     | No       | Bearer token for `/api/v1`. The API is off while this is empty                            |
| `DECK_VAULT_SIGN_UP_TOKEN` | No       | Token the sign-up form asks for. Set by `make prod-setup`. Empty means no token is needed |
| `ALLOW_SIGN_UP`            | No       | Set to `true` to let more people create accounts                                          |
| `ANTHROPIC_API_KEY`        | No       | Key for the chat assistant. Can be saved on the Settings page instead                     |

Keep `SECRET_KEY_BASE` safe and unchanged. With a different value, everyone is logged out and API keys saved on the Settings page can no longer be read and must be entered again.

After changing `.env.production`, run `make prod-up` again.

## Everyday commands

```bash
make prod-up       # start, or rebuild and restart after an update
make prod-down     # stop (data is kept)
make prod-logs     # follow logs from all services
make prod-backup   # copy the database to backups/
```

## Updating

```bash
git pull
make prod-backup
make prod-up
```

## Backup and restore

`make prod-backup` writes a consistent copy of the database to `backups/deck-vault-<date>-<time>.sqlite3` while the app keeps running. Copy that file somewhere off the machine.

Card images are not in the backup. The app can download them again from Scryfall.

To put a database back:

```bash
make prod-restore FILE=backups/deck-vault-20270101-120000.sqlite3
```

This asks for confirmation, stops the app, replaces the contents of the production database with the file, and starts the app again. The current database is overwritten, so run `make prod-backup` first if you might want it.

### Moving an existing collection in

`make prod-restore` also accepts a database from a development install (`vault/storage/development.sqlite3`). Migrations run on the next start. API keys saved on the Settings page of the old install were encrypted with a different secret, so enter them again.

## Logging out

Logging out ends every session of that account, on every device, and makes any copy of an old session cookie useless. The first start after updating from a version without this logs everyone out once.

## Network and HTTPS

The stack serves plain HTTP on the port you chose. That suits a trusted home network.

Do not expose that port to the internet directly. To reach the app from outside, put it behind a reverse proxy or tunnel that terminates HTTPS (Caddy, Traefik, nginx, Tailscale, Cloudflare Tunnel) and forward to `http://<host>:3000`.

With a proxy in front, set `TRUSTED_PROXIES` in `.env.production` to the address the proxy connects from (for a proxy on the same machine this is usually the Docker bridge gateway, for example `172.18.0.1`). Without it, the app treats the proxy as the visitor, so the login rate limit counts everyone together.

Give `TRUSTED_PROXIES` the exact address of the proxy, not a range. The app believes the visitor address that a trusted address reports, and failed logins are limited per visitor address. If the range includes machines that can open the app port directly, they can report a new address with every request and are never locked out.

With the proxy on the same machine, also set `DECK_VAULT_BIND=127.0.0.1`. The app port then listens on the machine itself only, so every request has to come through the proxy.

Also set `DECK_VAULT_HTTPS=true`. The app then marks its cookies `Secure` and sends `Strict-Transport-Security`. After that, log in through the HTTPS address only: the plain `http://<host>:3000` address no longer keeps you logged in.

Set `DECK_VAULT_HOSTS` to the names and addresses you use to open the app (for example `vault.home,192.168.1.20`). The app then refuses requests sent under any other host name, which blocks DNS rebinding attacks from web pages you visit.

## Troubleshooting

| Symptom                                             | Cause and fix                                                                     |
|-----------------------------------------------------|-----------------------------------------------------------------------------------|
| `SECRET_KEY_BASE is missing`, or env file not found | `.env.production` is missing or empty. Run `make prod-setup`                      |
| Port already in use                                 | Set `DECK_VAULT_PORT` in `.env.production` to a free port, then `make prod-up`    |
| Sets stay on "pending" and no images appear         | The `sidekiq` container is not running. Check `make prod-logs`                    |
| `/api/v1` returns 401                               | Set `DECK_VAULT_API_TOKEN` and send `Authorization: Bearer <token>`               |
| "Sign up is closed"                                 | An account already exists. Log in, or set `ALLOW_SIGN_UP=true` and `make prod-up` |
| "Blocked hosts" error page                          | The address you used is not in `DECK_VAULT_HOSTS`. Add it and run `make prod-up`  |
