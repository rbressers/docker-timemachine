#!/bin/bash
# Usage: tests/smoke.sh IMAGE
# Starts the image and checks login, writing, discovery and a restart.
set -euo pipefail

IMAGE=$1
NAME=tm-smoke-$$
PASS='p&a/s\s w$1"x'

cleanup() { docker rm -f "$NAME" >/dev/null 2>&1 || true; }
trap cleanup EXIT
fail() { echo "FAIL: $1" >&2; docker logs "$NAME" 2>&1 | tail -20 >&2 || true; exit 1; }

wait_healthy() {
    for _ in $(seq 30); do
        [ "$(docker inspect -f '{{.State.Health.Status}}' "$NAME")" = healthy ] && return
        sleep 1
    done
    fail "not healthy $1"
}

docker run -d --name "$NAME" "$IMAGE" >/dev/null
[ "$(timeout 10 docker wait "$NAME")" = 1 ] || fail "starts without TM_PASS"
cleanup

docker run -d --name "$NAME" --health-interval=2s --tmpfs /backups:mode=777 \
    -e TM_NAME='Smoke & Test' -e TM_PASS="$PASS" -e TM_QUOTA=1G "$IMAGE" >/dev/null
wait_healthy "after start"

smb() { docker exec -e PASSWD="$1" "$NAME" smbclient //127.0.0.1/timemachine -U timemachine -c "$2"; }
smb "$PASS" 'put /etc/hostname probe; ls probe; del probe' >/dev/null || fail "cannot write to the share"
if smb wrong ls >/dev/null 2>&1; then fail "accepts a wrong password"; fi
docker exec "$NAME" grep -q 'server string = Smoke & Test' /etc/samba/smb.conf || fail "name not applied"
docker exec "$NAME" grep -qx 'host-name=Smoke-Test' /etc/avahi/avahi-daemon.conf || fail "mDNS name not applied"

docker exec "$NAME" grep -q '<name>Smoke &amp; Test</name>' /etc/avahi/services/samba.service || fail "service name not applied"

docker restart -t 3 "$NAME" >/dev/null
wait_healthy "after restart"

docker exec "$NAME" pkill avahi-daemon
for _ in $(seq 20); do
    STATUS=$(docker inspect -f '{{.State.Health.Status}}' "$NAME")
    [ "$STATUS" = unhealthy ] && break
    sleep 1
done
[ "$STATUS" = unhealthy ] || fail "stays healthy without discovery"

cleanup
docker run -d --name "$NAME" --hostname somehost --health-interval=2s \
    -e TM_PASS=x -e TM_HOST_AVAHI=true "$IMAGE" >/dev/null
wait_healthy "with TM_HOST_AVAHI"
docker exec "$NAME" grep -qx 'host-name=somehost' /etc/avahi/avahi-daemon.conf || fail "host name not used"
docker exec "$NAME" grep -qx 'publish-addresses=no' /etc/avahi/avahi-daemon.conf || fail "still publishes addresses"
echo "OK"
