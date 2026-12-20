#!/usr/bin/env bash
# arch/make-iso.sh — build a bootable Starling Arch live installer ISO via archiso in Podman.
# usage: arch/make-iso.sh [output dir]
set -euo pipefail

REPO=$(realpath "$(dirname "$0")/..")
OUT=$(realpath -m "${1:-$REPO/output}")
mkdir -p "$OUT"

echo "==> Building Starling-Arch.iso in archlinux:latest container..."
podman run --rm --privileged \
  -v "$REPO:/src:ro" \
  -v "$OUT:/out" \
  docker.io/library/archlinux:latest \
  bash -euxo pipefail -c '
    pacman-key --init
    pacman -Sy --noconfirm archiso git jq

    cp -r /usr/share/archiso/configs/releng /tmp/profile
    # Bake Starling repo into the live ISO root
    mkdir -p /tmp/profile/airootfs/root/starling /tmp/profile/airootfs/usr/local/bin
    cp -a /src/. /tmp/profile/airootfs/root/starling/
    rm -rf /tmp/profile/airootfs/root/starling/output /tmp/profile/airootfs/root/starling/reference

    cat > /tmp/profile/airootfs/usr/local/bin/starling-install <<EOF
#!/usr/bin/env bash
exec /root/starling/arch/install.sh "\$@"
EOF
    chmod 755 /tmp/profile/airootfs/usr/local/bin/starling-install

    cat > /tmp/profile/airootfs/etc/motd <<EOF

  ★ Starling (Arch Linux) Live Installer
  1. Connect Wi-Fi if needed:  iwctl
  2. Start the installer:      starling-install

EOF

    sed -i \
      -e "s/^iso_name=.*/iso_name=\"Starling-Arch\"/" \
      -e "s/^iso_label=.*/iso_label=\"STARLING_ARCH\"/" \
      -e "s/^iso_publisher=.*/iso_publisher=\"Starling\"/" \
      -e "s/^iso_application=.*/iso_application=\"Starling Arch Installer\"/" \
      /tmp/profile/profiledef.sh

    mkarchiso -v -w /tmp/work -o /out /tmp/profile
    iso=$(ls -t /out/Starling-Arch-*.iso | head -n1)
    mv "$iso" /out/Starling-Arch.iso
    (cd /out && sha256sum Starling-Arch.iso > Starling-Arch.iso-CHECKSUM && ls -lh Starling-Arch.iso)
  '
