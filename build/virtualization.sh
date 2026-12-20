#!/usr/bin/env bash
# Virtual machines: virt-manager with KVM, Secure Boot and a virtual TPM (Windows 11), plus FreeRDP. Its own layer, like packages.sh.
# Single drivers instead of libvirt-daemon-kvm, which also brings iSCSI, Ceph and Gluster with their services.
set -euxo pipefail
need=(libvirt-daemon-driver-{qemu,network,nodedev,nwfilter,interface,secret,storage-core} libvirt-daemon-{config-network,proxy,log,lock} libvirt-client
  qemu-system-x86-core qemu-img qemu-ui-spice-core qemu-char-spice qemu-audio-spice qemu-device-display-{qxl,virtio-gpu,virtio-gpu-pci,virtio-vga} qemu-device-usb-{host,redirect}
  ipxe-roms-qemu edk2-ovmf swtpm swtpm-tools virt-manager virt-install virt-viewer freerdp)
timeout 900 dnf -y install --setopt=install_weak_deps=False "${need[@]}"
rpm -q "${need[@]}"
# An update doesn't bring /var along, so have every start create the folders these packages expect there
rpm -qa --qf '[%{FILENAMES} %{FILEMODES:octal} %{FILEUSERNAME} %{FILEGROUPNAME}\n]' \
  | awk '$1 ~ "^/var/(lib|cache|log)/(libvirt|swtpm)" && $2 ~ /^0?4[0-7][0-7][0-7][0-7]$/ {print "d", $1, substr($2,length($2)-3), $3, $4, "-"}' | sort -u > /usr/lib/tmpfiles.d/starling-virtualization.conf
grep -q '^d /var/lib/libvirt/images ' /usr/lib/tmpfiles.d/starling-virtualization.conf
dnf clean all; rm -rf /run/dnf /var/cache/* /var/log/dnf* /var/lib/dnf /var/lib/libvirt /var/lib/swtpm-localca /var/log/libvirt /var/log/swtpm
