#!/usr/bin/env bash
# Run once while you HAVE internet (the night before): downloads the base image and
# caches every dependency layer, so the live demo needs no network at all.
set -euo pipefail
cd "$(dirname "$0")"
docker pull python:3.12-slim
docker build --target test .
docker build --target release -t nafeer:prewarm .
echo "Cache is warm. Now test offline: turn Wi-Fi off and run ./pipeline.sh"
