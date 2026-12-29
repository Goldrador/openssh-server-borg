#!/bin/bash
set -euo pipefail
image=${1:-openssh-server-borg}
id=$(docker run -d --network none --platform "${PLATFORM:-linux/amd64}" --tmpfs /config \
    --tmpfs /backup:mode=1777 -e USER_NAME=backup -e BORG_ONLY=true "$image")
trap 'docker rm -fv "$id" >/dev/null' EXIT
docker exec -i "$id" bash -se <<'CHECK'
set -o pipefail
for i in {1..60}; do
    if nc -z 127.0.0.1 2222; then break; fi
    sleep 1
done
nc -z 127.0.0.1 2222
ssh-keygen -q -t ed25519 -N '' -f /tmp/key
cat /tmp/key.pub >> /config/.ssh/authorized_keys
echo "[127.0.0.1]:2222 $(cat /config/ssh_host_keys/ssh_host_ed25519_key.pub)" >/tmp/known
export BORG_RSH='ssh -o HostKeyAlgorithms=ssh-ed25519 -o StrictHostKeyChecking=yes -o UserKnownHostsFile=/tmp/known -o BatchMode=yes -i /tmp/key'
export BORG_REPO=ssh://backup@127.0.0.1:2222/backup/demo
export BORG_UNKNOWN_UNENCRYPTED_REPO_ACCESS_IS_OK=yes
cd /tmp
borg init --encryption=none
echo old > file
borg create ::old file
echo new > file
borg create ::new file
borg prune --keep-last 1
borg compact
test "$(borg list --short)" = new
test "$(borg extract --stdout ::new file)" = new
echo 'Borg backup, prune, compact and restore passed'
if borg init --encryption=none ssh://backup@127.0.0.1:2222/tmp/outside >result 2>&1; then exit 1; fi
grep -i 'path not allowed' result
$BORG_RSH -n -p 2222 backup@127.0.0.1 'touch /backup/shell' </dev/null || :
test ! -e /backup/shell
wrap=/usr/local/bin/borg-sshd
args=(-T -f /config/sshd/sshd_config -h /config/ssh_host_keys/ssh_host_ed25519_key)
env -u BORG_ONLY "$wrap" "${args[@]}" >legacy
/usr/sbin/sshd.pam "${args[@]}" >original
cmp legacy original
mkdir /backup/sub
BORG_RESTRICT_PATH=/backup/sub "$wrap" "${args[@]}" >restricted
grep -Fx 'forcecommand /usr/bin/borg serve --restrict-to-path /backup/sub' restricted
grep -Fx 'disableforwarding yes' restricted
grep -Fx 'permittty no' restricted
for bad in '' / /backup/.. /backup/missing '/backup/sub;true'; do
    if BORG_RESTRICT_PATH="$bad" "$wrap" "${args[@]}" >/dev/null; then exit 1; fi
done
echo 'Borg-only and default mode passed'
CHECK
