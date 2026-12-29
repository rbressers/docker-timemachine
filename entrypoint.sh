#!/bin/bash
set -euo pipefail

USER=${TM_USER:-timemachine}
PASS=${TM_PASS:-}
QUOTA=${TM_QUOTA:-1000G}
NAME=${TM_NAME:-NUC-TimeMachine}

if [ -z "$PASS" ]; then
    echo "ERROR: TM_PASS is not set. Choose a password for your backups." >&2
    exit 1
fi

echo "Configuring Time Machine: Name=$NAME, User=$USER, Quota=$QUOTA"

if ! id "$USER" &>/dev/null; then
    adduser -D -u 10000 -H "$USER"
fi

printf '%s\n%s\n' "$PASS" "$PASS" | smbpasswd -a -s "$USER"

# Escape characters that are special in a sed replacement
escape() { printf '%s' "$1" | sed 's/[&/\]/\\&/g'; }

sed -i "s/%%USER%%/$(escape "$USER")/g" /etc/samba/smb.conf
sed -i "s/%%QUOTA%%/$(escape "$QUOTA")/g" /etc/samba/smb.conf
sed -i "s/%%NAME%%/$(escape "$NAME")/g" /etc/samba/smb.conf

XML_NAME=$(printf '%s' "$NAME" | sed 's/&/\&amp;/g; s/</\&lt;/g')
sed -i "s/%h/$(escape "$XML_NAME")/" /etc/avahi/services/samba.service

if [ "${TM_HOST_AVAHI:-false}" = true ]; then
    # The host's own Avahi already publishes this address. Two daemons claiming it
    # keep renaming themselves, so refer to the host's name instead.
    MDNS_NAME=$(hostname -s)
    sed -i 's/^#*publish-addresses=.*/publish-addresses=no/' /etc/avahi/avahi-daemon.conf
else
    MDNS_NAME=$(printf '%s' "$NAME" | tr -cs 'A-Za-z0-9' '-' | cut -c1-63 | sed 's/^-*//; s/-*$//')
fi
sed -i "s/^#*host-name=.*/host-name=${MDNS_NAME:-timemachine}/" /etc/avahi/avahi-daemon.conf

mkdir -p /var/run/avahi-daemon
chown avahi:avahi /var/run/avahi-daemon
rm -f /var/run/avahi-daemon/pid
# Backups to a known address still work without discovery, so do not stop here
avahi-daemon --daemonize --no-drop-root \
    || echo "WARNING: Avahi did not start; your Mac will not find this server automatically." >&2

# Using the correct flag for Samba 4.22+
exec smbd --foreground --no-process-group --debug-stdout
