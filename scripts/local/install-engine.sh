#!/bin/sh
set -eu
apk add --no-cache ca-certificates docker docker-cli-compose docker-cli-buildx bash curl
docker --version
docker compose version
