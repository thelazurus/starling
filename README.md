# Starling

An opinionated, AI-native Linux desktop built on **Arch Linux**, **Btrfs + Snapper**, **Limine**, **niri**, and **Dux Shell (DMS)**.

> The previous Fedora bootc prototype is archived on the `fedora-legacy` branch.

## Highlights

- **Live Desktop & Graphical Installer:** Boots straight into the live Starling desktop (`niri` + `dms`) with a themed **Calamares** installer supporting offline ~60s installs, LUKS2 encryption, Btrfs subvolumes (`@`, `@home`, `@log`, `@pkg`, `@snapshots`), and dual-booting. (A CLI installer `starling-install` is also included for headless/automated installs.)
- **Rollback-First Bootloader:** **Limine** (`quiet: yes`, 3s timeout; press any key for the Starling HiDPI boot menu) paired with **Snapper** (`snap-pac` + `limine-snapper-sync` + `sd-btrfs-overlayfs`) so every update automatically creates a bootable snapshot.
- **Guided Security & Hardware Wizards:**
  - `starling secureboot` — guided `sbctl` UEFI Secure Boot enrollment (auto-resumes after BIOS reboot, keeps Microsoft OEM keys).
  - `starling tpm` — guided LUKS2 TPM2 auto-unlock via `systemd-cryptenroll`.
  - `starling biometrics` — fingerprint (`fprintd`, integrated with DMS parallel lockscreen & `dms-greeter`) and optional IR face unlock (`howdy`).
- **Desktop & AI Tooling:** Scrollable-tiling `niri` + `dux-shell` (`dms`) with custom Starling plugins (`starling` menu/themes, `starlingIndicators`, `starlingVolumeOsd`, `elsewhen` world clock), 25 curated themes, `voxtype` voice dictation, native `gpu-screen-recorder`, screen OCR (`starling ocr`), and an isolated agent desktop (`starling desktop`).
- **Virtualization Ready:** KVM/QEMU, `libvirt`, `edk2-ovmf`, `swtpm`, `virt-manager`, `virt-viewer`, and FreeRDP preinstalled.

## Building the Live ISO

Requires `podman` or `docker`:

```bash
sudo bash arch/make-iso.sh output
```

Produces `output/Starling.iso` and `output/Starling.iso-CHECKSUM` (caches prebuilt AUR packages in `output/aur-cache/` for fast rebuilds).

GitHub Actions (`.github/workflows/build-arch-iso.yml`) runs container verification on every push/PR to `main`, and builds/uploads the ISO on `workflow_dispatch` or `v*` tags.

## Everyday Commands

```bash
starling update         # sync Starling overlay, pacman -Syu, AUR, and Snapper
starling rollback       # list Snapper snapshots & rollback instructions
starling secureboot     # guided UEFI Secure Boot setup (sbctl)
starling tpm            # guided LUKS2 TPM2 auto-unlock
starling biometrics     # fingerprint & optional IR face unlock
starling tools          # greeter sync, MOTD toggle, and maintenance helpers
starling theme          # switch between 25 Starling themes
```
