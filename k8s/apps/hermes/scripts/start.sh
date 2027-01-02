#!/bin/bash
# Starts Hermes with the settings and agents from git. When those change, asks Hermes to stop
# once it is idle; Agent Sandbox then starts a new pod with the new version.
set -euo pipefail

git=/etc/hermes-git
keys=/etc/hermes-keys
home=/opt/data
overdue_after=$((24 * 60 * 60))

fingerprint() {
  find -L "$git" "$keys" /etc/hermes-pod -type f -not -path '*/..*' -exec sha256sum {} + | sort | sha256sum
}

healthy() { curl -sfm 5 -o /dev/null http://127.0.0.1:8642/health; }

started_with=$(fingerprint)

install -m 600 "$keys/default.env" "$home/.env"
install -m 600 "$git/config.yaml" "$home/config.yaml"
install -m 600 "$git/SOUL.md" "$home/SOUL.md"
# Comes with Hermes' own catalog, which pins its version. An installed copy is enough when offline.
hermes plugins install --force --enable advanced-delegation || [[ -d $home/plugins/advanced-delegation ]]

for source in "$git"/agents/*/; do
  name=$(basename "$source")
  # Hermes skips symlinks, and mounted files are symlinks.
  mkdir -p "/tmp/agents/$name"
  cp -RL "$source." "/tmp/agents/$name/"
  hermes profile install --force --yes "/tmp/agents/$name"
  install -m 600 "$keys/$name.env" "$home/profiles/$name/.env"
done

/opt/hermes/docker/entrypoint-dispatch.sh gateway run --no-supervise &
hermes=$!
trap 'kill -TERM "$hermes" 2>/dev/null' TERM INT

asked_at=
while kill -0 "$hermes" 2>/dev/null; do
  if [[ -n $asked_at ]]; then
    ((SECONDS - asked_at < overdue_after)) || touch /tmp/update-overdue
  elif healthy && [[ $(fingerprint) != "$started_with" ]]; then
    echo "Settings or version changed: asking Hermes to stop when idle"
    # USR1 waits for running work; TERM would cut it off.
    kill -USR1 "$hermes"
    asked_at=$SECONDS
  fi
  sleep 10 &
  wait $! || true
done

code=0
wait "$hermes" || code=$?
# Never 0: Agent Sandbox only replaces a pod that failed.
exit $((code == 0 ? 1 : code))
