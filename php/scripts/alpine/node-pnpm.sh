#!/usr/bin/env bash

set -euo pipefail

# Install Node.js current and pnpm via corepack (Alpine)
#
# We do NOT run `npm i -g --force npm` to self-upgrade npm. The npm
# bundled with Alpine's nodejs-current is good enough for the
# `npm --version` smoke check, and the real toolchain here is pnpm
# via corepack. Skipping the self-upgrade also keeps Alpine builds
# resilient to upstream npm releases that ship with a broken
# node_modules (see node-pnpm.sh for the Debian-side incident).
apk add --update --no-cache nodejs-current npm \
  && corepack enable \
  && corepack prepare pnpm@latest --activate \
  && rm -rf /usr/share/man /var/cache/apk/* \
    /root/.npm /root/.node-gyp /root/.gnupg /usr/lib/node_modules/npm/man \
    /usr/lib/node_modules/npm/doc /usr/lib/node_modules/npm/html /usr/lib/node_modules/npm/scripts
