#!/usr/bin/env bash
# arch/make-iso.sh — build the bootable Starling live desktop + Calamares installer ISO
# via archiso in Podman or Docker.
# usage: sudo bash arch/make-iso.sh [output dir]
set -euo pipefail

REPO=$(realpath "$(dirname "$0")/..")
OUT=$(realpath -m "${1:-$REPO/output}")
mkdir -p "$OUT"
CTR=${CONTAINER_ENGINE:-$(command -v podman || command -v docker || true)}
[[ -n $CTR ]] || { echo "Need podman or docker installed." >&2; exit 1; }

echo "==> Building Starling-Arch.iso (live Starling desktop + Calamares) via $CTR..."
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
    pacman -Syu --noconfirm --needed \
      archiso base-devel git jq python jdk-openjdk gradle gettext \
      extra-cmake-modules libglvnd ninja qt6-tools qt6-translations \
      kcoreaddons kpmcore libpwquality qt6-declarative qt6-svg yaml-cpp pybind11 boost

    # 1. Prebuild AUR packages + Calamares once (cached in /out/aur-cache for fast rebuilds)
    sed -i \
      -e "/^OPTIONS=/ s/\bdebug\b/!debug/" \
      -e "s|https::/usr/bin/curl |https::/usr/bin/curl -4 |" \
      -e "s/^#MAKEFLAGS=.*/MAKEFLAGS=\"-j\$(nproc)\"/" \
      /etc/makepkg.conf
    useradd -m builder
    mkdir -p /tmp/aur-build /tmp/aur-src /out/aur-cache /tmp/local-repo
    chown -R builder:builder /tmp/aur-build /tmp/aur-src /out/aur-cache
    su - builder -s /bin/bash <<AUR
set -euxo pipefail
export PKGDEST=/out/aur-cache
mapfile -t pkgs < <(grep -vE "^[[:space:]]*(#|\$)" /src/arch/aur-packages.txt)
pkgs+=(calamares)
for p in "\${pkgs[@]}"; do
  if ls /out/aur-cache/"\$p"-[0-9]*.pkg.tar.* >/dev/null 2>&1; then
    echo "==> Using cached AUR package: \$p"
    continue
  fi
  git clone --depth 1 "https://aur.archlinux.org/\$p.git" "/tmp/aur-build/\$p"
  if [[ \$p == calamares ]]; then
    sed -i "/packagechooser/d" "/tmp/aur-build/\$p/PKGBUILD"
  fi
  if [[ \$p == limine-* ]]; then
    (cd "/tmp/aur-build/\$p" && SRCDEST=/tmp/aur-src makepkg --noconfirm --nodeps --skippgpcheck --clean)
  else
    (cd "/tmp/aur-build/\$p" && makepkg --noconfirm --nodeps --skippgpcheck --clean)
  fi
done
AUR
    find /out/aur-cache -maxdepth 1 -name "*.pkg.tar.*" ! -name "*-debug-*" -exec cp -v {} /tmp/local-repo/ \;
    repo-add /tmp/local-repo/starling-aur.db.tar.gz /tmp/local-repo/*.pkg.tar.*

    # 2. Prepare archiso profile based on releng
    cp -r /usr/share/archiso/configs/releng /tmp/profile
    ai=/tmp/profile/airootfs

    # Add local AUR repo + ParallelDownloads to profile pacman.conf
    sed -i "s/^#ParallelDownloads.*/ParallelDownloads = 10/" /tmp/profile/pacman.conf
    cat >> /tmp/profile/pacman.conf <<LOCALREPO

[starling-aur]
SigLevel = Optional TrustAll
Server = file:///tmp/local-repo
LOCALREPO

    # Append full Starling desktop + AUR (except limine-* hooks, installed offline in post-install) + Calamares
    {
      cat /tmp/profile/packages.x86_64
      grep -vE "^[[:space:]]*(#|$)" /src/arch/packages.txt
      grep -vE "^[[:space:]]*(#|$)|^limine-" /src/arch/aur-packages.txt
      printf "%s\n" calamares python-yaml squashfs-tools polkit os-prober
    } | sort -u > /tmp/profile/packages.x86_64.new
    mv /tmp/profile/packages.x86_64.new /tmp/profile/packages.x86_64

    # 3. Bake Starling repo, prebuilt limine-* AUR pkgs, CLIs, plugins, 25 themes, 69 ported agents, icons & configs into airootfs
    install -d \
      "$ai/usr/share/starling/repo/aur-repo" \
      "$ai/usr/share/starling/palettes" \
      "$ai/usr/share/starling/niri" \
      "$ai/usr/share/starling/hypr" \
      "$ai/usr/share/starling/skills" \
      "$ai/usr/share/starling/licenses" \
      "$ai/usr/share/starling/keys" \
      "$ai/usr/bin" "$ai/usr/libexec" "$ai/usr/local/bin" \
      "$ai/etc/xdg/quickshell/dms-plugins" \
      "$ai/etc/niri" "$ai/etc/profile.d" "$ai/etc/environment.d" "$ai/etc/fonts/conf.d" \
      "$ai/etc/greetd" "$ai/etc/calamares" "$ai/etc/sudoers.d" \
      "$ai/etc/tmpfiles.d" "$ai/etc/sysusers.d" "$ai/etc/pacman.d" \
      "$ai/usr/lib/systemd/user" \
      "$ai/usr/share/applications" \
      "$ai/usr/share/icons/hicolor/scalable/apps" \
      "$ai/usr/share/icons/hicolor/256x256/apps" \
      "$ai/usr/share/pixmaps" \
      "$ai/etc/systemd/user/graphical-session.target.wants" \
      "$ai/etc/systemd/user/default.target.wants"

    cp -a /src/. "$ai/usr/share/starling/repo/"
    rm -rf "$ai/usr/share/starling/repo/output" "$ai/usr/share/starling/repo/reference"
    cp -v /tmp/local-repo/limine-*.pkg.tar.* "$ai/usr/share/starling/repo/aur-repo/"

    for f in /src/system/usr/bin/* /src/arch/bin/*; do
      [[ -f $f ]] && install -m755 "$f" "$ai/usr/bin/$(basename "$f")"
    done
    for f in /src/system/usr/libexec/*; do
      [[ -f $f ]] && install -m755 "$f" "$ai/usr/libexec/$(basename "$f")"
    done

    cp -a /src/system/etc/xdg/quickshell/dms-plugins/. "$ai/etc/xdg/quickshell/dms-plugins/"
    cp -a /src/system/usr/share/starling/. "$ai/usr/share/starling/"
    cp -a /src/themes/. "$ai/usr/share/starling/palettes/"
    install -m644 /src/arch/niri/base.kdl "$ai/usr/share/starling/niri/base.kdl"
    install -m644 /src/arch/hypr/base.lua "$ai/usr/share/starling/hypr/base.lua"
    install -m644 /src/build/themes.py "$ai/usr/share/starling/themes.py"
    python3 /src/build/themes.py "$ai/usr/share/starling/palettes" "$ai/usr/share/starling/themes"

    python3 /src/build/agents/port.py /src/vendor/omarchy /src/build/agents "$ai/usr/share/starling/agents"
    cp -a "$ai/usr/share/starling/agents/icons/"*.png "$ai/usr/share/icons/hicolor/256x256/apps/"
    rm -rf "$ai/usr/share/starling/agents/icons"

    [[ -d /src/system/usr/share/icons ]] && cp -a /src/system/usr/share/icons/. "$ai/usr/share/icons/"
    if [[ -f /src/build/boot/logo.svg ]]; then
      install -m644 /src/build/boot/logo.svg "$ai/usr/share/icons/hicolor/scalable/apps/starling.svg"
      install -m644 /src/build/boot/logo.svg "$ai/usr/share/pixmaps/starling.svg"
    fi

    install -m644 /src/system/etc/niri/local.kdl "$ai/etc/niri/local.kdl"
    printf "foot.desktop\n" > "$ai/etc/xdg/xdg-terminals.list"
    printf "ELECTRON_OZONE_PLATFORM_HINT=auto\n" > "$ai/etc/environment.d/10-starling-wayland.conf"
    install -m644 /src/system/etc/profile.d/starling-agents.sh "$ai/etc/profile.d/starling-agents.sh"
    if [[ -f /src/system/usr/share/fontconfig/conf.avail/45-starling.conf ]]; then
      install -Dm644 /src/system/usr/share/fontconfig/conf.avail/45-starling.conf "$ai/usr/share/fontconfig/conf.avail/45-starling.conf"
      ln -sf /usr/share/fontconfig/conf.avail/45-starling.conf "$ai/etc/fonts/conf.d/45-starling.conf"
    fi

    for u in starling-voxtype.service starling-crash-watch.service starling-skills.service starling-first-run.service starling-secureboot-resume.service; do
      [[ -f "/src/system/usr/lib/systemd/user/$u" ]] && install -m644 "/src/system/usr/lib/systemd/user/$u" "$ai/usr/lib/systemd/user/$u"
      ln -sf "/usr/lib/systemd/user/$u" "$ai/etc/systemd/user/graphical-session.target.wants/$u"
    done
    ln -sf /usr/lib/systemd/user/dms.service "$ai/etc/systemd/user/graphical-session.target.wants/dms.service"
    ln -sf /usr/lib/systemd/user/dsearch.service "$ai/etc/systemd/user/default.target.wants/dsearch.service"

    # 4. Calamares config, Starling branding & live Wayland launcher
    cp -a /src/arch/calamares/. "$ai/etc/calamares/"
    install -m644 /src/build/boot/logo.svg "$ai/etc/calamares/branding/starling/logo.svg"

    cat > "$ai/usr/local/bin/starling-calamares" <<EOF
#!/usr/bin/env bash
exec sudo env \\
  WAYLAND_DISPLAY="\${WAYLAND_DISPLAY:-wayland-1}" \\
  XDG_RUNTIME_DIR="\${XDG_RUNTIME_DIR:-/run/user/\$(id -u)}" \\
  QT_QPA_PLATFORM=wayland \\
  /usr/bin/calamares "\$@"
EOF
    chmod 755 "$ai/usr/local/bin/starling-calamares"

    cat > "$ai/usr/share/applications/starling-calamares.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Install Starling
GenericName=System Installer
Comment=Install Starling Linux to disk
Exec=/usr/local/bin/starling-calamares
Icon=starling
Terminal=false
Categories=System;
EOF

    cat > "$ai/usr/local/bin/starling-install" <<EOF
#!/usr/bin/env bash
exec /usr/share/starling/repo/arch/install.sh "\$@"
EOF
    chmod 755 "$ai/usr/local/bin/starling-install"

    # 5. Live user via systemd-sysusers (preserves all real package GIDs; removed on installed system)
    cat > "$ai/etc/sysusers.d/starling-live.conf" <<SYSU
u live 1000 "Starling Live" /home/live /bin/bash
m live wheel
m live video
m live audio
m live input
m live libvirt
m live greeter
SYSU
    printf "live ALL=(ALL) NOPASSWD: ALL\n" > "$ai/etc/sudoers.d/99-starling-live"
    chmod 440 "$ai/etc/sudoers.d/99-starling-live"
    printf "Z /home/live - live live -\n" > "$ai/etc/tmpfiles.d/starling-live.conf"

    # Seed /home/live with Starling desktop defaults + auto-launch Calamares
    lh="$ai/home/live"
    install -d "$lh/.config/niri/dms" "$lh/.config/foot" "$lh/.config/starling" \
      "$lh/.config/dms" "$lh/.config/dgop" "$lh/.config/gtk-3.0" "$lh/.config/gtk-4.0" \
      "$lh/.local/state/dms" "$lh/.local/share/color-schemes"
    cat > "$lh/.config/niri/config.kdl" <<NIRI
include "/usr/share/starling/niri/base.kdl"
include optional=true "dms/colors.kdl"
include optional=true "local.kdl"
NIRI
    cat > "$lh/.config/niri/local.kdl" <<LIVEKDL
// Auto-launch the Starling graphical installer in the live session
spawn-at-startup "sh" "-c" "sleep 2 && /usr/local/bin/starling-calamares"
LIVEKDL
    cat > "$lh/.config/foot/foot.ini" <<FOOT
term=xterm-256color
title=foot
locked-title=yes
app-id=foot
font=JetBrainsMono Nerd Font:size=11
font-bold=JetBrainsMono Nerd Font:size=11
font-italic=JetBrainsMono Nerd Font:size=11
font-bold-italic=JetBrainsMono Nerd Font:size=11
[cursor]
style=block
[main]
include=~/.config/foot/dank-colors.ini
include=~/.config/starling/foot-colors.ini
[colors-dark]
alpha=0.85
FOOT
    install -m644 "$ai/usr/share/starling/themes/starling/foot.ini" "$lh/.config/starling/foot-colors.ini"
    printf "starling\n" > "$lh/.config/starling/theme"
    : > "$lh/.config/starling/browser-asked"
    install -m644 /src/arch/dms/settings.json "$lh/.config/dms/settings.json"
    install -m644 /src/arch/dms/plugin_settings.json "$lh/.config/dms/plugin_settings.json"
    printf "2.2\n" > "$lh/.config/dms/.changelog-2.2"
    printf "1\n" > "$lh/.config/dms/.firstlaunch"
    jq ".dockPins.dock = [\"starling-calamares\", \"firefox\", \"org.gnome.Nautilus\", \"foot\"]" /src/arch/dms/session.json > "$lh/.local/state/dms/session.json"

    # 6. greetd auto-login into live Starling desktop + switch live networking to NetworkManager
    cat > "$ai/etc/greetd/config.toml" <<GREETD
[terminal]
vt = 1

[initial_session]
command = "niri-session"
user = "live"

[default_session]
command = "/usr/bin/dms-greeter --command niri --cache-dir /var/cache/dms-greeter"
user = "greeter"
GREETD

    rm -rf "$ai/etc/systemd/system/getty@tty1.service.d" \
           "$ai/etc/systemd/system/multi-user.target.wants/systemd-networkd.service" \
           "$ai/etc/systemd/system/multi-user.target.wants/iwd.service" \
           "$ai/etc/systemd/system/network-online.target.wants/systemd-networkd-wait-online.service" \
           "$ai/etc/systemd/system/sockets.target.wants/systemd-networkd.socket"
    install -d "$ai/etc/systemd/system/multi-user.target.wants" "$ai/etc/systemd/system/graphical.target.wants"
    ln -sf /usr/lib/systemd/system/greetd.service "$ai/etc/systemd/system/display-manager.service"
    ln -sf /usr/lib/systemd/system/NetworkManager.service "$ai/etc/systemd/system/multi-user.target.wants/NetworkManager.service"
    ln -sf /usr/lib/systemd/system/bluetooth.service "$ai/etc/systemd/system/multi-user.target.wants/bluetooth.service"
    ln -sf /usr/lib/systemd/system/power-profiles-daemon.service "$ai/etc/systemd/system/multi-user.target.wants/power-profiles-daemon.service"
    ln -sf /usr/lib/systemd/system/qemu-guest-agent.service "$ai/etc/systemd/system/multi-user.target.wants/qemu-guest-agent.service"
    ln -sf /usr/lib/systemd/system/graphical.target "$ai/etc/systemd/system/default.target"

    # Seed fast mirrors into the live ISO
    cp /etc/pacman.d/mirrorlist "$ai/etc/pacman.d/mirrorlist"

    # 7. Update profiledef.sh metadata + explicit executable permissions
    sed -i \
      -e "s/^iso_name=.*/iso_name=\"Starling\"/" \
      -e "s/^iso_label=.*/iso_label=\"STARLING_LIVE\"/" \
      -e "s/^iso_publisher=.*/iso_publisher=\"Starling\"/" \
      -e "s/^iso_application=.*/iso_application=\"Starling Linux Live Installer\"/" \
      -e "s/^airootfs_image_tool_options=.*/airootfs_image_tool_options=('-comp' 'zstd' '-Xcompression-level' '15')/" \
      /tmp/profile/profiledef.sh

    {
      echo "file_permissions[\"/etc/sudoers.d/99-starling-live\"]=\"0:0:440\""
      echo "file_permissions[\"/usr/local/bin/starling-install\"]=\"0:0:755\""
      echo "file_permissions[\"/usr/local/bin/starling-calamares\"]=\"0:0:755\""
      echo "file_permissions[\"/usr/share/starling/repo/arch/install.sh\"]=\"0:0:755\""
      echo "file_permissions[\"/usr/share/starling/repo/arch/sync.sh\"]=\"0:0:755\""
      echo "file_permissions[\"/usr/share/starling/repo/arch/calamares/scripts/post-install.sh\"]=\"0:0:755\""
      for f in "$ai"/usr/bin/* "$ai"/usr/libexec/* "$ai"/usr/share/starling/agents/bin/*; do
        [[ -f $f ]] && echo "file_permissions[\"${f#"$ai"}\"]=\"0:0:755\""
      done
    } >> /tmp/profile/profiledef.sh

    # 8. Build the ISO
    mkarchiso -v -w /tmp/work -o /out /tmp/profile
    iso=$(ls -t /out/Starling-*.iso | head -n1)
    mv "$iso" /out/Starling.iso
    (cd /out && sha256sum Starling.iso > Starling.iso-CHECKSUM && ls -lh Starling.iso)
  '
