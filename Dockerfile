ARG BASE_IMAGE=ghcr.io/linuxserver/openssh-server:latest
FROM ${BASE_IMAGE}

RUN apk add --no-cache borgbackup

# Keep upstream s6 supervision, UID switching and host key management.
# Fail the build if the upstream service stops using this launch command.
COPY borg-sshd /usr/local/bin/borg-sshd
RUN chmod 755 /usr/local/bin/borg-sshd && service=/etc/s6-overlay/s6-rc.d/svc-openssh-server/run \
    && grep -Fq '/usr/sbin/sshd.pam -D' "$service" \
    && sed -i 's|/usr/sbin/sshd.pam -D|/usr/local/bin/borg-sshd -D|' "$service"
