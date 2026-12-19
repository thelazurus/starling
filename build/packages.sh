#!/usr/bin/env bash
# Its own layer, before our files, so it is only redone when this list or the base changes
set -euxo pipefail
# dbus-daemon: dbus-run-session, for the agent desktop. ripgrep: agent usage. podman, crun: local models. The rest: what the hotkeys call.
need=(wtype wl-clipboard jq git-core dbus-daemon ripgrep podman crun)
rpm -q "${need[@]}" || timeout 600 dnf -y install --setopt=install_weak_deps=False "${need[@]}"
rpm -q "${need[@]}"
# JetBrains Mono with icons, from Terra (the base uses that repository too), checked against its signing key
v=$(rpm -E %fedora)
rpm -q jetbrainsmono-nerd-fonts || timeout 600 dnf -y install --setopt=install_weak_deps=False \
  --repofrompath="starling-terra,https://repos.fyralabs.com/terra$v" --setopt=starling-terra.gpgcheck=1 \
  --setopt=starling-terra.gpgkey="file:///tmp/keys/RPM-GPG-KEY-terra$v" --repo=starling-terra jetbrainsmono-nerd-fonts
rpm -q jetbrainsmono-nerd-fonts --qf '%{name} %{version} signed by %{sigpgp:pgpsig} %{rsaheader:pgpsig}\n'
dnf clean all; rm -rf /run/dnf /var/cache/* /var/log/dnf* /var/lib/dnf
