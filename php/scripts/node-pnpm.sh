#!/usr/bin/env bash

set -euo pipefail

# Install Node.js 22.x and pnpm via corepack (Debian/Ubuntu)
#
# We do NOT run `npm i -g --force npm` to upgrade npm, because some
# NodeSource nodejs releases (e.g. 22.22.2-1nodesource1) ship a broken
# bundled npm whose own node_modules is missing dependencies like
# `promise-retry`, which makes the self-upgrade fail before it can
# repair itself. The npm shipped by the .deb package is sufficient
# for `npm --version` smoke checks, and the real toolchain in this
# image is pnpm via corepack.
curl -fsSL https://deb.nodesource.com/setup_22.x | bash - \
  && DEBIAN_FRONTEND=noninteractive apt-get install -yq nodejs \
  && corepack enable \
  && corepack prepare pnpm@latest --activate
