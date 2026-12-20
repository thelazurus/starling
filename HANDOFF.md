# Handoff

For whoever works on Starling next, person or agent. State as of 2026-12-19, evening (US Central). Update or delete this file as things get done.
This repository is public: keep addresses, machine names, accounts and passwords out of it. The owner has private notes with those.

## The goal
A Fedora image-based desktop with as many of Omarchy's features as possible, the little things included, under its own name. Decided already:
- Fedora bootc image on Zirconium, niri and Dux Shell. Updates by themselves, and can go back a version.
- Reuse Omarchy's code (MIT, keep the license) only where nothing maintained exists. Prefer built-in features to new scripts.
- Agents keep their permission prompts. `build/agents/port.py` strips the flags that skip them and `ci/test.sh` checks.
- Keep it small: no promotion, announcements or listings.
- Ask the owner before pushing to `main` (it publishes to everyone's machine), before releases, and before anything that erases a disk.

## How things stand
| Part | State |
|---|---|
| Virtual machines (`build/virtualization.sh`) | On `main`, published as 20261220.5. Tested by updating an older install to it: Windows 11-style (Secure Boot, TPM) and Windows 7-style VMs start with blank disks, SELinux enforcing. Not tested: Windows itself, USB passthrough |
| Boot screen (`build/boot.sh`, `branding/watermark.sh`) | Maker's logo (BGRT), spinner, small logo at the bottom. Verified on both the live ISO and an encrypted installed system (LUKS password prompt + Starling watermark, Secure Boot on) |
| Default apps in the background (`flatpak-preinstall.timer`) | Built, passes `ci/test.sh`, and verified enabled (`flatpak-preinstall.service` disabled) on a freshly installed system. Includes `com.dec05eba.gpu_screen_recorder` |
| Installer (`iso/`, `make-iso.sh`) | **Working** — verified end-to-end with Secure Boot + LUKS encryption + `compress=zstd:1` + new account login + `bootc upgrade --check` against signed `ghcr.io/thelazurus/starling:latest`. Remaining: check live desktop on 3D hardware, decide where to host the 6.7 GB ISO |
| Bar toggle cluster, CLIs & keybinds (`starlingIndicators`, `starlingSpacer`, `starling-reminder`, `starling-capture-screenrecording`, `starling-cluster-state`) | Integrated into the image, enabled by default with chromeless bar, true-center clock, auto-weather, and `Mod+K` / menu Shortcuts using DMS's scrollable keybinds viewer. Verified loading in `dms`. Screen recording still needs an end-to-end test once `gpu_screen_recorder` finishes its system Flatpak preinstall |
| World clock (`elsewhen`, ported from Omarchy MIT) | Integrated via `vendor/omarchy` + `build/agents/port.py` + `dms-plugins/elsewhen`. Verified loading in `dms` with timezone probe, `toggle`, and `globe` IPC working with zero QML errors |

Nothing after commit 3636736 is on `main` or published.

## Next: remaining installer checks
`./build-local.sh && ci/test.sh && ./make-iso.sh` makes `output/Starling.iso` (6.7 GB, about 10 minutes with 8 cores; needs about 25 GB free).
It is a live USB with Fedora's Anaconda (web version), which installs a copy of Starling packed inside the ISO.

Verified end-to-end (Secure Boot on, LUKS encryption):
1. Live ISO boots, `cage` fallback opens the branded Anaconda web UI automatically without 3D graphics, and Anaconda loads `bootc --source-imgref=oci:/usr/lib/starling/install/oci`.
2. Encrypted install completes cleanly; `post-scripts/updates.ks` rewrites the ostree `.origin` to `ostree-image-signed:docker://ghcr.io/thelazurus/starling:latest`.
3. Installed system boots with Secure Boot on, shows the Starling LUKS password screen, mounts `/sysroot` with `compress=zstd:1`, lets the new account sign in with `sudo`, has `flatpak-preinstall.timer` enabled, and passes `bootc upgrade --check` against the signed registry image.

Still to check:
1. Unencrypted install (same path without LUKS) and the live desktop itself on hardware/VM **with** 3D graphics.
2. Rebuild `Starling.iso` once the bar/Elsewhen changes are ready on `main`.
3. Where the ISO will be kept (GitHub release files cap at 2 GB; no automatic ISO builds exist yet).

## After that
1. **Agent skills** (asked for): Omarchy's `omarchy` skill has seven topic guides, plus make-app, make-game, make-plugin and contribute. Ours is
   30 lines plus three small ones, in `system/usr/share/starling/skills/`. Dux Shell's source has its own `dms-plugin-dev` skill to build on
   (check its license). Try every command on a running Starling before writing it down. Our skill and menu say
   `~/.config/DankMaterialShell`; Dux 2.2's docs say `~/.config/dms`: check which is right.
2. **Hotkeys and menu entries**: many gaps are features Dux already has and we don't show. See `docs/omarchy-parity.md`.
3. The rest of that list.

## Worth knowing
- **Testing in a VM:** niri needs 3D graphics (virtio with GL). Without it only the login service and command-line checks work. QEMU's firmware has a
  logo, so the boot screen can be tested. The image includes the QEMU guest agent.
- **Installing the published image onto a disk for tests from plain Fedora:** Fedora's security policy lacks some of Starling's labels, so
  `make-usb.sh` fails at `setfiles` unless Starling's own policy is loaded first. On a Starling machine it just works.
- **rpm prints folder modes as `40755`, not `040755`.** `/var` isn't part of an update: folders there need tmpfiles.d, as in `virtualization.sh`.
- **Managing VMs asks for a password** unless the user joins the `libvirt` group. Left that way on purpose: agents would get the same power.
- **Slow downloads:** GitHub, Flathub and others sometimes crawled on 2026-12-19. `build/cache/` (not in git) may hold the dictation program and its
  `SHA256SUMS.txt`; the checksum is verified either way.
- `bootc switch` to the name already in use does nothing; `bootc upgrade` is what fetches a new build.
- GitHub builds only `main` and pull requests; other branches publish nothing. A pull request builds and tests without publishing.
