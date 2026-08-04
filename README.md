> # ⚠️ This repository has MOVED
>
> Development now lives at **<https://gitlab.castris.com/abkrim/gitlab-ci-pipeline-php>**.
>
> This repository is **archived and receives no further changes**. The content below is frozen at the state of 2026-08-03 and is kept for historical reference only — it documents PHP 8.4/8.3 and predates the PHP 8.5 matrix, the GitLab CI pipeline and every fix made since.
>
> The Docker images are still published to the same place: **[abkrim/laravel-gitlab-ci](https://hub.docker.com/r/abkrim/laravel-gitlab-ci)** on Docker Hub — they are now built and pushed by the GitLab pipeline instead of GitHub Actions.

---

# Laravel GitLab CI Docker Image (PHP 8.4 / 8.3)

> **Important Note**: This repository is an independent fork of the original project [edbizarro/gitlab-ci-pipeline-php](https://github.com/edbizarro/gitlab-ci-pipeline-php).
>
> **Credits and Acknowledgments**: All credit for the initial work belongs to [@edbizarro](https://github.com/edbizarro) and the contributors of the original project. This fork maintains respect and recognition for the original work.

## Docker Hub Repository

**Repository**: [abkrim/laravel-gitlab-ci](https://hub.docker.com/repository/docker/abkrim/laravel-gitlab-ci/general)
**GitHub**: [abkrim/gitlab-ci-laravel](https://github.com/abkrim/gitlab-ci-laravel)

**Available Tags**:
- `abkrim/laravel-gitlab-ci:8.4` (also available as `latest`) — current
- `abkrim/laravel-gitlab-ci:8.4-alpine`, `8.4-fpm`, `8.4-fpm-min`, `8.4-chromium`
- `abkrim/laravel-gitlab-ci:8.3` and its variants — kept for projects still on 8.3
- Multi-arch support: `linux/amd64` and `linux/arm64`

## Image Specifications

- **Base**: `php:8.4` (Debian) — 8.3 images also available under `:8.3*` tags
- **Package Manager**: pnpm (Node 22 via corepack)
- **Included Tools**: Composer 2, Node 22 + pnpm, Redis, APCu, PDO MySQL, Imagick, Xdebug (coverage), git, jq, rsync, unzip, zip
- **MySQL CLI**: Configured for local environment (no TLS) via `~/.my.cnf`

## Differences from Original Project

This fork focuses on modern PHP versions and replaces Yarn with pnpm (Node 22 via corepack). PHP 8.4 is the current default (aliased to `:latest`); PHP 8.3 is still built and security-patched on the weekly/monthly schedule. The original project included multiple PHP versions (7.3, 7.4, 8.0, 8.3) and used Yarn as the Node.js package manager.

## Usage

### Quick Start (Local Development)

Run Laravel tests with MySQL 8.0 and Redis running separately:

```bash
docker run --rm -it -v "$PWD":/var/www/html -w /var/www/html abkrim/laravel-gitlab-ci:8.4 bash -lc 'composer install --no-interaction --prefer-dist && pnpm install && cp .env.example .env && php artisan key:generate && php artisan migrate --force && ./vendor/bin/pest -v'
```

### GitLab CI/CD Usage (Recommended Setup)

Below is a production-ready example focused on GitLab CI/CD (not local), with:
- Composer and pnpm caches bound to the project workspace
- MySQL/Redis services
- DB readiness wait
- Optional artifacts

```yaml
stages:
  - test

image: abkrim/laravel-gitlab-ci:8.4

services:
  - name: mysql:8.0
    alias: mysql
  - name: redis:7
    alias: redis

variables:
  # Database defaults for tests
  MYSQL_ROOT_PASSWORD: root
  MYSQL_DATABASE: homestead
  MYSQL_USER: homestead
  MYSQL_PASSWORD: secret
  DB_CONNECTION: mysql
  DB_HOST: mysql
  DB_PORT: "3306"
  DB_DATABASE: homestead
  DB_USERNAME: homestead
  DB_PASSWORD: secret
  # Redis
  REDIS_HOST: redis
  REDIS_PORT: "6379"
  # Laravel app
  APP_ENV: testing
  # Optionally set APP_KEY in GitLab CI variables; otherwise we generate one

cache:
  key:
    files:
      - composer.lock
      - pnpm-lock.yaml
  paths:
    - vendor/
    - .composer-cache/
    - .pnpm-store/
  policy: pull-push

test:
  stage: test
  script:
    # Show tool versions (handy for logs)
    - composer --version
    - pnpm --version
    # Install dependencies with local caches so GitLab can cache them
    - export COMPOSER_CACHE_DIR=.composer-cache
    - composer install --no-interaction --prefer-dist --no-progress --ansi
    - pnpm install --frozen-lockfile --store-dir .pnpm-store
    # App bootstrap
    - cp .env.example .env
    - php artisan key:generate --force
    # Wait for MySQL service to be ready
    - until mysql -hmysql -uroot -p"$MYSQL_ROOT_PASSWORD" -e "SELECT 1" >/dev/null 2>&1; do echo "Waiting for MySQL..."; sleep 3; done
    # Run migrations and tests (Pest by default)
    - php artisan migrate --force
    - ./vendor/bin/pest -v
  artifacts:
    when: always
    paths:
      - storage/logs/
```

#### Optional: JUnit and coverage artifacts

If you want to publish test reports and coverage to GitLab UI, you can add:

```yaml
test:
  stage: test
  variables:
    XDEBUG_MODE: coverage
    COMPOSER_CACHE_DIR: .composer-cache
  script:
    - composer --version
    - pnpm --version
    - composer install --no-interaction --prefer-dist --no-progress --ansi
    - pnpm install --frozen-lockfile --store-dir .pnpm-store
    - cp .env.example .env
    - php artisan key:generate --force
    - until mysql -hmysql -uroot -p"$MYSQL_ROOT_PASSWORD" -e "SELECT 1" >/dev/null 2>&1; do echo "Waiting for MySQL..."; sleep 3; done
    - php artisan migrate --force
    # Produce JUnit + Clover coverage (Pest)
    - mkdir -p build
    - ./vendor/bin/pest --ci --log-junit build/junit.xml --coverage-clover build/coverage.xml
  artifacts:
    when: always
    paths:
      - build/
      - storage/logs/
    reports:
      junit: build/junit.xml
      # Or use coverage_report for GitLab's Coverage visualization
      # coverage_report:
      #   coverage_format: cobertura
      #   path: build/coverage.xml
```

Notes:
- Replace Pest with PHPUnit if you prefer: `./vendor/bin/phpunit -v` (use `--log-junit` and `--coverage-clover` accordingly).
- For Laravel Dusk, consider a Chromium-enabled image (e.g., `abkrim/laravel-gitlab-ci:8.4-chromium`, if published) or add a Selenium service. Configure `APP_URL` and ensure your app is served during the job.
- If you rely on Redis in tests, set `CACHE_DRIVER=redis` and `QUEUE_CONNECTION=redis`.


### Docker Compose Example

If you need local MySQL/Redis, here's a minimal docker-compose example:

```yaml
services:
  mysql:
    image: mysql:8.0
    environment:
      MYSQL_ROOT_PASSWORD: root
      MYSQL_USER: homestead
      MYSQL_PASSWORD: secret
      MYSQL_DATABASE: homestead
  redis:
    image: redis:7
  app:
    image: abkrim/laravel-gitlab-ci:8.4
    command: ["sleep","infinity"]
    volumes:
      - ./:/var/www/html
    environment:
      DB_HOST: mysql
      DB_PORT: 3306
      DB_DATABASE: homestead
      DB_USERNAME: homestead
      DB_PASSWORD: secret
      REDIS_HOST: redis
      REDIS_PORT: 6379
```

### GitLab CI Example

Example `.gitlab-ci.yml` for tests with pnpm + Pest:

```yaml
stages:
  - test

image: abkrim/laravel-gitlab-ci:8.4

services:
  - name: mysql:8.0
  - name: redis:7

variables:
  MYSQL_ROOT_PASSWORD: root
  MYSQL_USER: homestead
  MYSQL_PASSWORD: secret
  MYSQL_DATABASE: homestead
  DB_HOST: mysql
  DB_PORT: "3306"
  REDIS_HOST: redis
  REDIS_PORT: "6379"

cache:
  paths:
    - vendor
    - node_modules

test:
  stage: test
  script:
    - composer install --no-interaction --prefer-dist
    - pnpm install
    - cp .env.example .env
    - php artisan key:generate
    - php artisan migrate --force
    - ./vendor/bin/pest -v
```

## Notes

- This image uses pnpm (not Yarn). Node 22 via corepack.
- Xdebug is configured in coverage mode for PHP 8.x (coverage in Pest if you enable it in your commands).
- The `mysql` client is configured without TLS to facilitate local usage; PDO in Laravel doesn't require changes by default.

## License

MIT (same as the original project).

---

## Original Project

This fork is based on the excellent work of:

- **Original Repository**: [edbizarro/gitlab-ci-pipeline-php](https://github.com/edbizarro/gitlab-ci-pipeline-php)
- **Original Author**: [@edbizarro](https://github.com/edbizarro)
- **Original License**: MIT

The original project provided Docker images optimized for GitLab CI with multiple PHP versions (7.3, 7.4, 8.0, 8.3) and different variants (Alpine, FPM, Chromium). This fork maintains the philosophy and structure of the original project, but focuses on modern PHP versions with pnpm as the Node.js package manager.

### Why This Fork?

- The original project appears to have limited maintenance
- Focus on modern PHP versions with active development
- Migration from Yarn to pnpm for better performance and dependency management
- Independent maintenance without depending on the original project
- Flexible approach to add new PHP versions as needed

If the original project returns to regular activity, it's recommended to consider contributing directly to that repository.

## Docker Hub Integration

This repository is designed to work with Docker Hub's automated builds. The images are automatically built and pushed to [abkrim/laravel-gitlab-ci](https://hub.docker.com/repository/docker/abkrim/laravel-gitlab-ci/general) when changes are pushed to this repository.

### Building Images Locally

To build images locally for testing:

```bash
# Build PHP 8.4 default image
docker build -t abkrim/laravel-gitlab-ci:8.4 -f php/8.4/Dockerfile .

# Build Alpine variant
docker build -t abkrim/laravel-gitlab-ci:8.4-alpine -f php/8.4/alpine/Dockerfile .

# Build FPM variant
docker build -t abkrim/laravel-gitlab-ci:8.4-fpm -f php/8.4/fpm/Dockerfile .

# Or use the helper script: ./build.sh <variant> <tag>
./build.sh default 8.4
./build.sh fpm-min 8.4
./build.sh chromium 8.3   # still works for the 8.3 tree
```

### Multi-arch Builds

For multi-architecture builds (AMD64 and ARM64):

```bash
# Build and push multi-arch (PHP 8.4 default)
docker buildx build --platform linux/amd64,linux/arm64 \
  -t abkrim/laravel-gitlab-ci:8.4 -f php/8.4/Dockerfile --push .
```
