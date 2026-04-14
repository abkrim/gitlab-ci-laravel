# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Repository purpose

Fork of `edbizarro/gitlab-ci-pipeline-php` that builds Docker images for Laravel CI on GitLab/Docker Hub as `abkrim/laravel-gitlab-ci`. Active focus is PHP 8.3 (also `latest`), with PHP 8.4 staged and legacy 7.3/7.4/8.0 kept for reference. Node 22 + pnpm (corepack) replaces Yarn from the upstream project.

## Architecture

The repo is essentially a **Dockerfile generator/builder**, not application code. Understanding the layout requires reading the interaction between `php/<version>/<variant>/Dockerfile` and the shared install scripts in `php/scripts/`.

- **`php/<version>/Dockerfile`** — Debian-based default image (`FROM php:X.Y`). Copies `php/scripts/*.sh` into `/tmp` and runs `packages.sh`, `extensions.sh`, `node-pnpm.sh` in sequence, then creates the `php` user, installs `goss`, and runs `cleanup.sh`.
- **`php/<version>/{alpine,fpm,fpm-min,chromium}/Dockerfile`** — Variants. Alpine variants use scripts from `php/scripts/alpine/` instead. `fpm-min` uses `minimal-packages.sh` + `minimal-extensions.sh` for a slimmer Laravel runtime. `chromium` layers Chromium on top for Laravel Dusk.
- **`php/scripts/*.sh`** — Shared shell scripts that install OS packages, PHP extensions, and Node+pnpm. These are the real source of truth for what ends up in the image; edits here affect every Debian variant. The alpine subdirectory mirrors them for Alpine.
- **`tests/goss-*.yaml`** — `goss` assertions (binaries present, PHP extensions loaded, versions). Run inside the built image; they are the canonical sanity check for a build.
- **`.github/workflows/`** — Three workflows:
  - `docker-build.yml` — builds `default`, `alpine`, `fpm`, `chromium` variants of 8.3 on push to `main`/`master`/tags, multi-arch (amd64+arm64), pushes to Docker Hub.
  - `docker-rebuild-security.yml` — weekly (Sun 02:00 UTC) no-cache rebuild for OS security patches.
  - `docker-rebuild-monthly.yml` — monthly (day 1, 03:00 UTC) no-cache rebuild with `pull: true` for full base-image refresh. Produces timestamped tags (`8.3-YYYYMMDD`, `8.3-YYYYMM`) alongside rolling tags. See `SECURITY_UPDATES.md` for the full tagging strategy.

### Key implementation details

- `packages.sh` and `extensions.sh` are expected to run `apt-get upgrade -y` before and after install, then `autoremove` + `clean`. This is deliberate and part of the security-update pipeline — do not remove those steps when editing.
- The image runs as the unprivileged `php` user with passwordless sudo, `$HOME=/home/php`, and workdir `/var/www/html`. `~/.my.cnf` disables TLS so the `mysql` CLI works against local/service containers without extra flags (PDO is unaffected).
- `build.sh` parses the PHP version from the tag with `PHP_DIR="${TAG%%-*}"`, so tags like `8.4-rc1` still resolve to `php/8.4/<variant>`.

## Common commands

### Build a single variant locally

```bash
./build.sh default 8.3      # php/8.3/Dockerfile            -> abkrim/laravel-gitlab-ci:8.3
./build.sh alpine  8.3      # php/8.3/alpine/Dockerfile     -> :8.3-alpine
./build.sh fpm     8.3      # php/8.3/fpm/Dockerfile        -> :8.3-fpm
./build.sh fpm-min 8.3      # php/8.3/fpm-min/Dockerfile    -> :8.3-fpm-min
./build.sh chromium 8.3     # php/8.3/chromium/Dockerfile   -> :8.3-chromium
```

`build.sh` prompts before pushing. Use `8.4` as the tag to target the PHP 8.4 tree.

### Build all 8.3 variants at once

```bash
docker compose -f docker-compose.build.yml build
```

### Multi-arch build (matches CI)

```bash
docker buildx build --platform linux/amd64,linux/arm64 \
  -t abkrim/laravel-gitlab-ci:8.3 -f php/8.3/Dockerfile --push .
```

### Run the goss test suite against a built image

```bash
docker run --rm -t -v "$PWD":/var/www/html \
  local/gitlab-ci-pipeline-php:8.3 goss -g tests/goss-8.3.yaml v
```

To run a single assertion, edit the relevant `tests/goss-*.yaml` temporarily or use `goss -g <file> v --format documentation` for verbose output. There is no "single test" runner — goss files are evaluated as a whole.

### Full local verification pipeline (build + goss + stack)

```bash
./scripts/verify-local-php83.sh
```

Builds `local/gitlab-ci-pipeline-php:8.3`, starts MySQL 8.0 + Redis via `docker-compose.local.yml`, runs goss, and leaves a `php83` container running for manual exec. Note: `docker-compose.local.yml` mounts `/Users/abkrim/SitesLR12/sitelight` into the container — adjust the volume before running on another machine.

### Exec into the running local stack

```bash
docker compose -f docker-compose.local.yml exec php83 bash
```

## When editing

- **Changing installed packages or PHP extensions:** edit `php/scripts/packages.sh` / `extensions.sh` (and the `alpine/` counterparts if the change should apply there). Then rebuild the affected variants and run the matching `tests/goss-*.yaml`. Update the goss file if you add/remove a binary or extension.
- **Adding a new PHP version:** create `php/<X.Y>/Dockerfile` (copy from 8.3 as template), add variant subdirs as needed, create `tests/goss-<X.Y>.yaml`, and add a matrix entry to `.github/workflows/docker-build.yml`.
- **Touching CI workflows:** the security/monthly rebuilds rely on `no-cache: true` and (for monthly) `pull: true`. Preserve these — they are the mechanism that keeps the rolling tags patched. See `SECURITY_UPDATES.md`.
- **Tag strategy:** rolling tags (`8.3`, `latest`, `8.3-alpine`, …) are mutable and get overwritten by every rebuild. Timestamped tags (`8.3-YYYYMMDD`, `8.3-YYYYMM`) are immutable and intended for reproducible CI pinning. Do not repurpose timestamped tags.
