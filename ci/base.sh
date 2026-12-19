#!/usr/bin/env bash
# Pull the base image, refusing it unless Zirconium signed it. Prints its digest.
set -euo pipefail
cd "$(dirname "$0")"; base=ghcr.io/zirconium-dev/zirconium
w=$(mktemp -d); trap 'rm -rf "$w"' EXIT; mkdir "$w/d"
printf 'docker:\n  %s:\n    use-sigstore-attachments: true\n' "$base" > "$w/d/base.yaml"
jq -n --arg b "$base" --arg k "$PWD/zirconium.pub" '{default:[{type:"reject"}],transports:{docker:{($b):[{type:"sigstoreSigned",keyPath:$k,signedIdentity:{type:"matchRepository"}}]}}}' > "$w/policy.json"
# podman unshare: Ubuntu lets podman, but not skopeo, make the sandbox that rootless image storage needs
for n in 1 2 3; do
  podman unshare skopeo --policy "$w/policy.json" --registries.d "$w/d" copy -q "docker://$base:latest" "containers-storage:$base:latest" >&2 && break
  ((n < 3)) || { echo "Couldn't get a correctly signed base image" >&2; exit 1; }; sleep 15
done
podman image inspect "$base:latest" --format '{{.Digest}}'
