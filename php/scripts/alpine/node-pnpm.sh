#!/usr/bin/env bash

set -euo pipefail

# Install Node.js LTS and pnpm via npm (Alpine)
#
# Alpine's `nodejs` package tracks the active Node LTS line. We install
# pnpm with a plain `npm i -g`: corepack is no longer an option on
# Alpine — upstream Node stopped bundling it (Node 25+) and Alpine's
# nodejs/nodejs-current packages don't ship it either, so
# `corepack enable` fails with "command not found"
# (weekly rebuild #25, 2026-08-02).
#
# We do NOT run `npm i -g --force npm` to self-upgrade npm. The npm
# bundled with Alpine's nodejs is good enough for the
# `npm --version` smoke check, and the real toolchain here is pnpm.
# Skipping the self-upgrade also keeps Alpine builds
# resilient to upstream npm releases that ship with a broken
# node_modules (see node-pnpm.sh for the Debian-side incident).
apk add --update --no-cache nodejs npm \
  && npm install -g pnpm@latest \
  && rm -rf /usr/share/man /var/cache/apk/* \
    /root/.npm /root/.node-gyp /root/.gnupg /usr/lib/node_modules/npm/man \
    /usr/lib/node_modules/npm/doc /usr/lib/node_modules/npm/html /usr/lib/node_modules/npm/scripts
