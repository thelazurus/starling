#!/usr/bin/env bash
# Turn localhost/starling:dev into a virtual machine called "starling-test".
# Only creates /var/lib/libvirt/images/starling-test.raw and that VM.
# Undo: virsh -c qemu:///system undefine --nvram starling-test; sudo rm /var/lib/libvirt/images/starling-test.raw
set -euo pipefail
img=localhost/starling:vm disk=/var/lib/libvirt/images/starling-test.raw vm=starling-test
[[ $EUID -ne 0 ]] || { echo "Run this as yourself; it asks for sudo when needed."; exit 1; }
if virsh -c qemu:///system dominfo $vm >/dev/null 2>&1; then echo "$vm already exists. Remove it first (see the top of this script)."; exit 1; fi
sudo test ! -e $disk || { echo "$disk already exists; not touching it."; exit 1; }
echo "== adding the test login"
podman build --pull=never -q -t "$img" "$(dirname "$0")/vm"
echo "== handing the image to the system's podman"
podman save "$img" | sudo podman load
echo "== writing the disk (40 GB, grows as it fills)"
sudo truncate -s 40G $disk
sudo podman run --rm --privileged --pid=host --security-opt label=type:unconfined_t \
  -v /dev:/dev -v /var/lib/containers:/var/lib/containers -v /var/lib/libvirt/images:/out \
  "$img" bootc install to-disk --generic-image --via-loopback --filesystem btrfs --wipe /out/starling-test.raw
sudo restorecon $disk
echo "== creating the VM"
virt-install --connect qemu:///system --name $vm --memory 6144 --vcpus 4 --cpu host-passthrough \
  --import --disk path=$disk,format=raw,bus=virtio,discard=unmap --os-variant fedora-unknown --boot uefi \
  --network network=default --graphics spice,listen=none,gl.enable=yes --video virtio,accel3d=yes \
  --channel spicevmc --channel unix,target.type=virtio,target.name=org.qemu.guest_agent.0 --noautoconsole
echo "Done. Log in as: test / starling"
echo "Open it with: virt-manager -c qemu:///system --show-domain-console $vm"
