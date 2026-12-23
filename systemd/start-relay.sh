#!/usr/bin/env bash
set -euo pipefail
set -a; . /etc/openremote/config.env; set +a
exec /opt/openremote/open-remote relay \
  -listen=0.0.0.0:3478 \
  -relay-bind=0.0.0.0 \
  -public-ip="${TURN_PUBLIC_IP}" \
  -min-port=49160 -max-port=49259 -tcp
