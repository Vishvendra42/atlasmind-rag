#!/bin/sh
set -eu
if docker info >/dev/null 2>&1; then
    exit 0
fi
if ! pgrep -x dockerd >/dev/null 2>&1; then
    mkdir -p /var/log
    nohup dockerd --host=unix:///var/run/docker.sock \
        --exec-opt native.cgroupdriver=cgroupfs \
        >/var/log/atlasmind-docker.log 2>&1 </dev/null &
fi
attempt=0
until docker info >/dev/null 2>&1; do
    attempt=$((attempt + 1))
    if [ "$attempt" -ge 30 ]; then
        tail -n 30 /var/log/atlasmind-docker.log
        exit 1
    fi
    sleep 1
done
