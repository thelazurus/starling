# Starling

A Fedora image-based desktop: niri + Dux Shell, with an Omarchy-like layer on top.

| Path | What |
|---|---|
| `Containerfile`, `build/` | the recipe. `build.sh` runs the checks, `rebrand.sh` the naming, `themes.py` makes themes |
| `system/` | files copied into the image. `usr/bin/starling` is the helper command |
| `system/etc/xdg/quickshell/dms-plugins/starling/` | Dux plugin: menu (Super+Space), agents panel, theme picker |
| `system/usr/share/starling/menu.json` | the menu's entries; a user adds their own in `~/.config/starling/menu.json` |
| `system/usr/libexec/starling-desktop` | the agent's own desktop (second niri in a window) |
| `build/packages.sh`, `build/keys/` | extra packages, in a cached layer; Terra's public signing key |
| `vendor/omarchy/` | untouched copy of Omarchy's agents panel, its commands and its local model engine (MIT). Refresh with `vendor/import.sh` |
| `build/agents/` | `port.py` converts that copy for Starling and Dux; `bin/` holds our versions of the commands that needed Arch or Hyprland |
| `build/virtualization.sh` | virtual machines (virt-manager, KVM, virtual TPM) and FreeRDP, in their own layer. Managing VMs asks for your password; `sudo usermod -aG libvirt $USER` stops that, but gives every program you run that power |
| `build/boot.sh`, `build/boot/` | the boot screen, in its own cached layer (it rebuilds the 239 MB initramfs) |
| `system/usr/share/flatpak/preinstall.d/starling.preinstall` | default apps, from Flathub (installed on first boot, and again when this list changes) |
| `system/usr/share/applications/niri-mimeapps.list` | which app opens what |
| `system/usr/libexec/starling-brave-origin` | Brave Origin from Brave's signed package, in the user's home, with a daily update timer. Drop it if Flathub ever carries it |
| `themes/` | palettes, in Omarchy's format |
| `vm/`, `make-vm.sh` | test VM only (weak password): never publish that image |
| `make-usb.sh` | installs the published image onto a USB stick (or an image for one): keeps changes, updates itself, grows to fill the stick |
| `iso/`, `make-iso.sh` | the installer: a live USB with Fedora's Anaconda. `make-iso.sh` turns a finished image into an ISO (with [Titanoboa](https://github.com/ublue-os/titanoboa), pinned) that installs without internet |
| `branding/watermark.sh` | draws the small logo at the bottom of the boot screen |
| `build-local.sh` | build `localhost/starling:dev` |

Maintenance: refresh the base (`podman pull ghcr.io/zirconium-dev/zirconium:latest`), rebuild, test in the VM. The build stops if the base
changes something Starling relies on. Workaround to remove one day: the `boot.automount` mask (see `build.sh`).

Working on this? Start with [HANDOFF.md](HANDOFF.md).

## Automatic builds

`.github/workflows/build.yml` runs daily and on every push to `main`. It skips the build if neither the base nor this repository changed.

| Step | What |
|---|---|
| `ci/base.sh` | pulls the base and refuses it unless Zirconium signed it |
| `build-local.sh` | the build itself, the same one used by hand |
| `ci/test.sh` | last checks on the finished image; nothing is published if one fails |
| `ci/publish.sh` | signs and uploads, checks the signature, and only then moves `latest` |

Needs the repository secrets `SIGNING_KEY` and `SIGNING_PASSWORD`; the public half is `build/keys/starling.pub`, which also goes into the
image so that machines accept only signed updates. GitHub pauses scheduled builds after 60 days without a commit.

## License

MIT for what is written here. `vendor/omarchy/` is Omarchy's, also MIT, with its own LICENSE. The finished image is built on
Zirconium (AGPL v3 or later) and Fedora, which keep their own licenses; see `system/usr/share/starling/licenses/CREDITS.txt`.
