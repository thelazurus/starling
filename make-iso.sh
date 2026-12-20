#!/usr/bin/env bash
# Turn a finished Starling image into an installer ISO.   usage: make-iso.sh [image] [output folder]
set -euo pipefail
cd "$(dirname "$0")"; img=${1:-localhost/starling:dev} out=$(realpath -m "${2:-output}")
tb=cb43b4b # Titanoboa, pinned: it makes the ISO from the live image
w=$(mktemp -d -p "${TMPDIR:-/var/tmp}"); trap 'podman unshare rm -rf "$w"' EXIT; mkdir -p "$out"
echo "== packing what will be installed"
podman unshare skopeo copy -q --dest-compress-format zstd "containers-storage:$img" "oci:$w/payload"
echo "== building the live system"
podman build --pull=never --cap-add sys_admin --security-opt label=disable --squash -v "$w/payload:/payload:ro" --build-arg BASE="$img" -t localhost/starling-live iso
echo "== making the ISO"
git clone -q https://github.com/ublue-os/titanoboa "$w/titanoboa"; git -C "$w/titanoboa" checkout -q "$tb"
podman run --rm --cap-add sys_admin --security-opt label=disable -v "$w/titanoboa/build_iso.sh:/src/build_iso.sh:ro" \
  --mount type=image,source=localhost/starling-live,dst=/rootfs -v "$out:/output" quay.io/fedora/fedora:latest bash /src/build_iso.sh
(cd "$out" && sha256sum Starling.iso > Starling.iso-CHECKSUM && ls -lh Starling.iso)
