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

## Lecciones aprendidas

### 2026-04-14 — NodeSource puede publicar `nodejs` .deb con el `npm` bundled roto
**Contexto:** `php/scripts/node-pnpm.sh` (y la variante Alpine) durante el primer build local de `abkrim/laravel-gitlab-ci:8.4` en arm64.
**Problema:** El build moría en la línea `RUN bash ./node-pnpm.sh` con `npm error code MODULE_NOT_FOUND / Cannot find module 'promise-retry'`. El script ejecutaba `npm i -g --force npm` después de instalar `nodejs 22.22.2-1nodesource1`, y el `npm` bundled de NodeSource no podía ni arrancar para reinstalarse a sí mismo.
**Causa raíz:** NodeSource publica los `.deb` manualmente y a veces sale una versión con el árbol `node_modules` del `npm` incompleto. La línea `npm i -g --force npm` era cargo-cult heredado del fork original y no aportaba nada — el toolchain real de esta imagen es `pnpm vía corepack`, que se activa en la línea anterior y funciona independientemente de si `npm` está sano.
**Solución:** Commit `9f253ba` elimina `npm i -g --force npm && npm cache clean --force` en el script Debian, y `npm i -g --force npm` en el script Alpine. Se preserva el `rm -rf` de cleanup. El `npm --version` que chequea `goss-*.yaml` sigue pasando porque el `npm` que trae NodeSource funciona para ese smoke test aunque no se pueda reinstalar.
**Regla derivada:** No reinstalar `npm` a sí mismo en los scripts de build. `corepack enable && corepack prepare pnpm@latest --activate` es la cadena correcta. Si en el futuro hay que actualizar `npm` por alguna razón concreta, pinear la versión (`npm@10.x.y`) en vez de `--force npm`, y considerar instalarlo vía `corepack prepare npm@X.Y.Z --activate` (corepack también gestiona npm), nunca via `npm` reinstalándose.

### 2026-04-14 — `docker buildx imagetools create` es una operación de registry, no local
**Contexto:** Tras buildar y pushear `abkrim/laravel-gitlab-ci:8.4` multi-arch con `docker buildx build --push`, el tag `:latest` en Docker Hub seguía apuntando a una imagen 8.3 porque el comando solo tenía un `-t :8.4`.
**Problema:** La primera reacción instintiva es "pues rebuildo con `-t :latest` también", pero eso son 3-5 minutos más de build multi-arch para algo que es puramente un cambio de etiqueta.
**Causa raíz:** `docker buildx imagetools create -t repo:new-tag repo:existing-tag` habla directamente con el registry (dos llamadas HTTP: GET manifest + PUT manifest bajo el nuevo tag). No descarga la imagen, no la toca localmente, no hay rebuild. Es el equivalente moderno multi-arch-aware de `docker pull + tag + push` pero instantáneo. El nombre `imagetools` despista porque suena a operación local.
**Solución:** `docker buildx imagetools create -t abkrim/laravel-gitlab-ci:latest abkrim/laravel-gitlab-ci:8.4` — 2 segundos, Docker Hub actualizado inmediatamente, mismo digest multi-arch preservado. Verificable con `docker buildx imagetools inspect <tag>` comparando el campo `Digest:`.
**Regla derivada:** Para mover un tag entre manifests existentes en el registry (retag, promover a `:latest`, alias de versiones), usar `buildx imagetools create` en vez de rebuildar. Requiere `docker login` activo. Funciona incluso desde máquinas que nunca han buildado la imagen — solo necesitan conectividad al registry.

### 2026-04-14 — Matriz multi-versión en Actions: usar flag `is_latest` por row en vez de blanket `:latest`
**Contexto:** Los 3 workflows originales (`docker-build.yml`, `docker-rebuild-monthly.yml`, `docker-rebuild-security.yml`) tenían hardcoded en cada build:
```yaml
tags: |
  ${{ env.REGISTRY }}/${{ env.IMAGE_NAME }}:${{ matrix.tag }}
  ${{ env.REGISTRY }}/${{ env.IMAGE_NAME }}:latest
```
**Problema:** Con una sola versión de PHP (8.3) este patrón funcionaba por accidente: todas las variantes tagueaban `:latest` y el último job en terminar (orden arbitrario) se quedaba como `:latest`. Al añadir PHP 8.4 a la matriz, ese "last-wins" se vuelve caótico — `:latest` podía acabar apuntando a `8.3-alpine` o `8.4-chromium` al azar. Además, conceptualmente mal: `:latest` debería ser **una** imagen específica (el default de la versión actual), no "lo último que se construyó".
**Causa raíz:** La matriz original asumía "PHP 8.3 es lo único que existe", así que `:latest` era implícito. Al escalar a multi-versión, la ausencia de una decisión explícita sobre qué row es el `:latest` canónico se convierte en un bug.
**Solución:** En `feat/php-8.4` (PR #1), cada entrada de la matriz lleva un campo `is_latest: true|false`, y un step `Compute tags` lee ese flag vía `env:` para decidir si añadir `:latest` a la lista de tags del `docker/build-push-action`. Solo la row `{variant: default, tag: '8.4'}` tiene `is_latest: true`. Ver `.github/workflows/docker-build.yml` post-merge de PR #1 para el patrón completo.
**Regla derivada:** Al añadir una nueva versión PHP a los workflows, mover el `is_latest: true` a la nueva row `default` y poner `false` en la antigua. Solo UNA row en toda la matriz debe tener `is_latest: true`. Aprovechar para mover la construcción de `tags:` a un step `Compute tags` separado que lea `matrix.*` vía `env:` (no inline `${{ }}` en el campo `tags:` del action), por higiene de workflow injection según guidelines de GitHub.
