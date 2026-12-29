FROM alpine:latest

# Stick to stable packages for maximum compatibility
RUN apk add --no-cache \
    samba \
    samba-client \
    samba-common-tools \
    bash \
    avahi

COPY smb.conf /etc/samba/smb.conf
COPY entrypoint.sh /entrypoint.sh
COPY samba.service /etc/avahi/services/samba.service

# There is no D-Bus in this image and Avahi exits without it unless told otherwise.
# The default service files announce SSH, which this image does not run.
RUN chmod +x /entrypoint.sh && mkdir -p /backups \
    && sed -i 's/^#*enable-dbus=.*/enable-dbus=no/' /etc/avahi/avahi-daemon.conf \
    && grep -qx 'enable-dbus=no' /etc/avahi/avahi-daemon.conf \
    && rm -f /etc/avahi/services/ssh.service /etc/avahi/services/sftp-ssh.service

EXPOSE 445 137/udp 138/udp 139 5353/udp

# Unhealthy when Samba stops answering or auto-discovery has stopped
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s \
    CMD nc -z 127.0.0.1 445 && pgrep -x avahi-daemon >/dev/null || exit 1

ENTRYPOINT ["/entrypoint.sh"]
