#!/usr/bin/env bash
# Ensures *-extraction-studio-backend containers that use jdbc:postgresql://synergy-db:...
# are attached to the main stack network so host "synergy-db" resolves.
set -euo pipefail

SYNERGY_NET="${SYNERGY_DOCKER_NETWORK:-synergytechhub-vscode_synergy-network}"

if ! docker network inspect "$SYNERGY_NET" &>/dev/null; then
  echo "Error: network not found: $SYNERGY_NET" >&2
  exit 1
fi

attached=0

while IFS= read -r name; do
  [[ -z "$name" ]] && continue
  datasource="$(docker inspect "$name" --format '{{range .Config.Env}}{{println .}}{{end}}' | grep '^SPRING_DATASOURCE_URL=' || true)"
  if [[ "$datasource" != *synergy-db* ]]; then
    continue
  fi

  nets="$(docker inspect "$name" --format '{{range $k,$v := .NetworkSettings.Networks}}{{$k}} {{end}}')"
  if echo "$nets" | grep -q "$SYNERGY_NET"; then
    continue
  fi

  docker network connect "$SYNERGY_NET" "$name"
  echo "Attached $name to $SYNERGY_NET"
  attached=$((attached + 1))
done < <(docker ps -a --format '{{.Names}}' | grep -E 'extraction-studio-backend$' || true)

echo "Done: newly attached=${attached}"
