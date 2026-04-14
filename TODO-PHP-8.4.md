# TODO: buildar y subir imágenes PHP 8.4 a Docker Hub

## Contexto

El proyecto Sitelight (MR !122) committea `composer.lock` con `symfony/* v8.0.8` que requieren PHP 8.4. El runner de GitLab CI usa `abkrim/laravel-gitlab-ci:8.4` en `.gitlab-ci.yml` pero esa imagen **no existe todavía** en Docker Hub (último push: `8.3` en 2026-01-04).

Hasta que esta imagen esté publicada, el CI de Sitelight en `chore/track-composer-lock` y en `fix/bug-detected-issue-20260413-crash-kernel` fallará con:

```
manifest for abkrim/laravel-gitlab-ci:8.4 not found: manifest unknown
```

## Lo que ya está hecho en este repo

Sesión del 2026-04-14:

- Creado `php/8.4/Dockerfile` (default)
- Creado `php/8.4/alpine/Dockerfile`
- Creado `php/8.4/fpm/Dockerfile`
- Creado `php/8.4/fpm-min/Dockerfile`
- Creado `php/8.4/chromium/Dockerfile`
- `build.sh` refactorizado: ya no hardcodea `php/8.3/`, deriva el directorio PHP del tag (`PHP_DIR="${TAG%%-*}"`). Soporta además la variante `fpm-min` que faltaba
- Scripts de instalación (`php/scripts/*.sh`) no tienen versión hardcodeada, se reutilizan

## Lo que hay que hacer

### 1. Build local en arm64 + amd64

Necesitamos multi-arch porque los runners son linux/amd64 pero Abdelkarim buildea en macOS arm64. Con `docker buildx`:

```bash
cd ~/development/gitlab-ci-pipeline-php

# Login si no está activo
docker login

# Crear/seleccionar un builder multi-arch (una sola vez)
docker buildx create --name multiarch --use 2>/dev/null || docker buildx use multiarch
docker buildx inspect --bootstrap

# Build + push directo (multi-arch no se puede cargar localmente, hay que push)
docker buildx build --platform linux/amd64,linux/arm64 \
  -t abkrim/laravel-gitlab-ci:8.4 \
  -f php/8.4/Dockerfile \
  --push .

# Repetir para las demás variantes si se usan:
docker buildx build --platform linux/amd64,linux/arm64 \
  -t abkrim/laravel-gitlab-ci:8.4-alpine \
  -f php/8.4/alpine/Dockerfile --push .

docker buildx build --platform linux/amd64,linux/arm64 \
  -t abkrim/laravel-gitlab-ci:8.4-fpm \
  -f php/8.4/fpm/Dockerfile --push .

docker buildx build --platform linux/amd64,linux/arm64 \
  -t abkrim/laravel-gitlab-ci:8.4-fpm-min \
  -f php/8.4/fpm-min/Dockerfile --push .

docker buildx build --platform linux/amd64,linux/arm64 \
  -t abkrim/laravel-gitlab-ci:8.4-chromium \
  -f php/8.4/chromium/Dockerfile --push .
```

**Mínimo imprescindible para desbloquear Sitelight:** solo `8.4` (default). Las demás variantes se pueden hacer después si ningún proyecto las consume todavía.

### 2. Alternativa con el script

El `build.sh` actualizado también funciona, pero hace build single-arch + push interactivo — sirve si se buildea en una máquina linux/amd64:

```bash
./build.sh default 8.4
./build.sh alpine 8.4
./build.sh fpm 8.4
./build.sh fpm-min 8.4
./build.sh chromium 8.4
```

### 3. Verificación

Tras publicar, comprobar que el tag aparece:

```bash
curl -s "https://hub.docker.com/v2/repositories/abkrim/laravel-gitlab-ci/tags?page_size=10" \
  | python3 -c "import sys,json; [print(t['name']) for t in json.loads(sys.stdin.read())['results']]"
```

Y retrigger del pipeline de Sitelight !122:

```bash
cd ~/SitesLR12/sitelight
glab api "projects/root%2Fsitelight/pipeline" -X POST -f "ref=chore/track-composer-lock"
```

### 4. Post-publicación

- Commit de los nuevos Dockerfiles + `build.sh` en este repo. Tag del repo tipo `v8.4.0` si se sigue alguna convención
- Actualizar `DOCKER_HUB.md` y `README.md` si listan las variantes disponibles por versión PHP
- Borrar este TODO cuando esté todo publicado y el pipeline de Sitelight esté verde

## Bloqueo actual

El MR !122 de Sitelight está bloqueado esperando esta imagen. También cualquier rama futura de Sitelight con dependencias symfony 8.0.x (básicamente toda la post-upgrade Laravel 13).
