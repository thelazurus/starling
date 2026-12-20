# Updates come from the internet, and must be signed
%post --erroronfail --nochroot
set -e
for o in /mnt/sysimage/ostree/deploy/default/deploy/*.origin; do
  sed -i 's|^container-image-reference=.*|container-image-reference=ostree-image-signed:docker://ghcr.io/thelazurus/starling:latest|' "$o"
  grep -q '^container-image-reference=ostree-image-signed:docker://ghcr.io/thelazurus/starling:latest$' "$o"
done
%end
