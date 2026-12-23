#!/usr/bin/env bash
set -euo pipefail
set -a; . /etc/openremote/config.env; set +a
exec /opt/openremote/open-remote signal \
  -listen=127.0.0.1:8080 \
  -trusted-proxy-ip=127.0.0.1 \
  -account-dir=/var/lib/openremote/accounts \
  -relay-video-kbps="${RELAY_VIDEO_KBPS:-0}" \
  -stun-url="stun:${TURN_DOMAIN}:3478" \
  -turn-url="turn:${TURN_DOMAIN}:3478?transport=udp" \
  -turn-tcp-url="turn:${TURN_DOMAIN}:3478?transport=tcp" \
  -flutter-web-dir=/opt/openremote/web
