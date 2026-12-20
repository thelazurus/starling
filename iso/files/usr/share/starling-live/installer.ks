bootc --source-imgref=oci:/usr/lib/starling/install/oci
# Fedora's atomic installs ignore the root mount options otherwise (rhbz#2332319)
bootloader --append "rootflags=compress=zstd:1"
%include /usr/share/anaconda/post-scripts/updates.ks
