#!/usr/bin/env bash
# Build localhost/starling:dev from the base image already on this machine. GitHub runs this too.
# New base first: ci/base.sh
set -euo pipefail
cd "$(dirname "$0")"; base=ghcr.io/zirconium-dev/zirconium:latest
# A fixed file date: a layer that didn't really change stays identical, so updates stay small
podman build --pull=never --timestamp 1 --build-arg BUILD_DATE="$(date -u +%FT%TZ)" --build-arg VERSION="${VERSION:-$(date -u +%Y%m%d.%H%M)}" \
  --label starling.base="$(podman image inspect "$base" --format '{{.Digest}}')" --label starling.commit="${GITHUB_SHA:-local}" \
  --label org.opencontainers.image.source=https://github.com/thelazurus/starling "$@" -t localhost/starling:dev .
