#!/usr/bin/env bash
# Sign and upload an image. "latest" moves only after the signed upload is checked, so machines never see a bad one.
# usage: ci/publish.sh <local image> <registry/repo> <version>     SIGNING_KEY (contents) and SIGNING_PASSWORD from the environment
set -euo pipefail
img=$1 repo=$2 version=$3; tls=${TLS_VERIFY:-true}; pub=${PUBLIC_KEY:-$(dirname "$0")/../build/keys/starling.pub}
[[ -s $pub ]] || { echo "No public key at $pub" >&2; exit 1; }
umask 077; w=$(mktemp -d); trap 'rm -rf "$w"' EXIT; mkdir "$w/d"
printf %s "${SIGNING_KEY:?}" > "$w/key"; printf %s "${SIGNING_PASSWORD:?}" > "$w/pass"
printf 'docker:\n  %s:\n    use-sigstore-attachments: true\n' "$repo" > "$w/d/starling.yaml"
jq -n --arg r "$repo" --arg k "$(realpath "$pub")" '{default:[{type:"reject"}],transports:{docker:{($r):[{type:"sigstoreSigned",keyPath:$k,signedIdentity:{type:"matchRepository"}}]}}}' > "$w/policy.json"
s=(skopeo --registries.d "$w/d")
podman unshare "${s[@]}" copy --dest-tls-verify="$tls" --dest-compress-format zstd --digestfile "$w/digest" --sign-by-sigstore-private-key "$w/key" --sign-passphrase-file "$w/pass" "containers-storage:$img" "docker://$repo:$version"
digest=$(<"$w/digest")
# What a machine does: accept it only with our signature. Manifest and signature, no need to download it all again.
"${s[@]}" --policy "$w/policy.json" copy -q --src-tls-verify="$tls" --dest-tls-verify="$tls" --preserve-digests "docker://$repo@$digest" "docker://$repo:latest"
[[ $(skopeo inspect --tls-verify="$tls" --format '{{.Digest}}' "docker://$repo:latest") == "$digest" ]]
echo "Published $repo:$version ($digest)"
