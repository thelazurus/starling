#!/usr/bin/env bash
# arch/make-iso.sh — build a bootable Starling Arch live installer ISO via archiso in Podman.
# usage: arch/make-iso.sh [output dir]
set -euo pipefail

REPO=$(realpath "$(dirname "$0")/..")
OUT=$(realpath -m "${1:-$REPO/output}")
mkdir -p "$OUT"
CTR=${CONTAINER_ENGINE:-$(command -v podman || command -v docker || true)}
[[ -n $CTR ]] || { echo "Need podman or docker installed." >&2; exit 1; }

echo "==> Building Starling-Arch.iso in archlinux:latest container via $CTR..."
"$CTR" run --rm --privileged --security-opt label=disable \
  -v "$REPO:/src:ro" \
  -v "$OUT:/out" \
  docker.io/library/archlinux:latest \
  bash -euxo pipefail -c '
    cat > /etc/pacman.d/mirrorlist <<M
Server = https://geo.mirror.pkgbuild.com/\$repo/os/\$arch
Server = https://mirror.rackspace.com/archlinux/\$repo/os/\$arch
Server = https://mirrors.kernel.org/archlinux/\$repo/os/\$arch
M
    sed -i "s/^#ParallelDownloads.*/ParallelDownloads = 10/" /etc/pacman.conf
    pacman-key --init
    pacman-key --populate archlinux
    pacman -Syu --noconfirm --needed archiso base-devel git jq jdk-openjdk gradle gettext

    cp -r /usr/share/archiso/configs/releng /tmp/profile
    # Bake Starling repo into the live ISO root
    mkdir -p /tmp/profile/airootfs/root/starling/aur-repo \
             /tmp/profile/airootfs/usr/local/bin \
             /tmp/profile/airootfs/etc/pacman.d
    cp -a /src/. /tmp/profile/airootfs/root/starling/
    rm -rf /tmp/profile/airootfs/root/starling/output /tmp/profile/airootfs/root/starling/reference

    # Prebuild AUR packages once at ISO build time so installs are fast and clean
    sed -i -e "/^OPTIONS=/ s/\bdebug\b/!debug/" -e "s|https::/usr/bin/curl |https::/usr/bin/curl -4 |" /etc/makepkg.conf
    useradd -m builder
    mkdir -p /tmp/aur-build /tmp/aur-src /out/aur-cache
    chown -R builder:builder /tmp/aur-build /tmp/aur-src /out/aur-cache
    su - builder -s /bin/bash <<AUR
set -euxo pipefail
export PKGDEST=/out/aur-cache
mapfile -t pkgs < <(grep -vE "^[[:space:]]*(#|\$)" /src/arch/aur-packages.txt)
for p in "\${pkgs[@]}"; do
  if ls /out/aur-cache/"\$p"-[0-9]*.pkg.tar.* >/dev/null 2>&1; then
    echo "==> Using cached AUR package: \$p"
    continue
  fi
  git clone --depth 1 "https://aur.archlinux.org/\$p.git" "/tmp/aur-build/\$p"
  if [[ \$p == limine-* ]]; then
    (cd "/tmp/aur-build/\$p" && SRCDEST=/tmp/aur-src makepkg --noconfirm --nodeps --skippgpcheck --clean)
  else
    (cd "/tmp/aur-build/\$p" && makepkg --noconfirm --nodeps --skippgpcheck --clean)
  fi
done
AUR
    find /out/aur-cache -maxdepth 1 -name "*.pkg.tar.*" ! -name "*-debug-*" -exec cp -v {} /tmp/profile/airootfs/root/starling/aur-repo/ \;

    # Seed fast mirrors + parallel downloads in the live ISO
    cp /etc/pacman.d/mirrorlist /tmp/profile/airootfs/etc/pacman.d/mirrorlist
    sed -i "s/^#ParallelDownloads.*/ParallelDownloads = 10/" /tmp/profile/pacman.conf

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
    cat >> /tmp/profile/profiledef.sh <<PERMS
file_permissions["/usr/local/bin/starling-install"]="0:0:755"
file_permissions["/root/starling/arch/install.sh"]="0:0:755"
file_permissions["/root/starling/arch/sync.sh"]="0:0:755"
PERMS

    mkarchiso -v -w /tmp/work -o /out /tmp/profile
    iso=$(ls -t /out/Starling-Arch-*.iso | head -n1)
    mv "$iso" /out/Starling-Arch.iso
    (cd /out && sha256sum Starling-Arch.iso > Starling-Arch.iso-CHECKSUM && ls -lh Starling-Arch.iso)
  '
