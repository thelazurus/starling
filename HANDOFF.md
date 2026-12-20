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
| Boot screen (`build/boot.sh`, `branding/watermark.sh`) | Maker's logo (BGRT), spinner, small logo at the bottom. Seen working on the live ISO in a VM with Secure Boot. Not seen on an installed system, nor with the disk password box |
| Default apps in the background (`flatpak-preinstall.timer`) | Built and passes `ci/test.sh`. Not tried on a first boot |
| Installer (`iso/`, `make-iso.sh`) | **Not working yet**, see below |
| Hardware trial on a laptop from USB (`make-usb.sh`) | Done by the owner in another session; results aren't in this file |

Nothing after commit 3636736 is on `main` or published.

## Next: the installer
`./build-local.sh && ci/test.sh && ./make-iso.sh` makes `output/Starling.iso` (6.7 GB, about 10 minutes with 8 cores; needs about 25 GB free).
It is a live USB with Fedora's Anaconda (web version), which installs a copy of Starling packed inside the ISO.

Works: booting with Secure Boot, the boot screen, all installer pages including encryption and the account.

The one full install attempt **failed** with `rsync ... exited with status 23`. Cause, confirmed: the `anaconda-core` package overwrote our
`interactive-defaults.ks`, so Anaconda tried to copy the live system instead of installing the packed image.
`iso/build.sh` now installs our file (`installer.ks`) after the packages and checks it. **That fix has not been built or tested.**

Also changed since the last ISO, tried by hand on the running live system but not yet part of a built ISO:
- `starling-live-session`: niri shows nothing without 3D graphics ("software EGL renderers are skipped"), so after 20 s the live USB opens only
  the installer, in `cage`. Needed for "basic graphics" and for simple VMs.
- The live user signs in as a normal session; `bootloader-update.service` is off on the live system; white logo in the installer's header.

Then check, in this order:
1. The install finishes, with and without encryption. `post-scripts/updates.ks` must leave the origin file pointing at the signed online image.
2. The installed system starts with Secure Boot on, the disk password box shows, the new account can sign in, `bootc upgrade` works.
3. The live desktop itself, on a machine or VM **with** 3D graphics (so far only the fallback was seen).
4. Where the ISO will be kept. GitHub release files can't be over 2 GB. The owner hasn't decided; no automatic ISO builds exist.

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
