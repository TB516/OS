# What's in the OS

How the installed system behaves and what it includes. See the [build guide](building.md) for how the image is built.

## Desktop

The desktop is niri with the Hydatos shell; see [the niri session](#niri-session) below. Native desktop apps are Files, Disks and Ghostty, alongside GTK/GNOME libraries, portals and the oo7 keyring. The Hydatos shell covers the bar, launcher, notifications, lock screen, idle management, polkit prompts, wallpaper, network, Bluetooth, sound and power modes. Modern network printers are discovered automatically through Avahi; manual printer setup and queue management use CUPS's web page at `http://localhost:631`, and Thunderbolt devices use `boltctl`.

The login screen is ReGreet, run by greetd inside a dedicated niri instance (`/etc/greetd/niri.kdl`) as the `greeter` account. It offers every session in `/usr/share/wayland-sessions`, which is just niri. greetd's PAM configuration unlocks the oo7 keyring on login. The login screen does not run a screen reader (Orca is available after login). The installer creates the first account; see [installer releases](installer.md).

Ghostty is the preferred terminal, including Ctrl+Alt+T. The build installs its resources through Dakota's full Ghostty recipe. A local filter preserves that cached artifact and permits its bundled `terminfo/g/ghostty` entry to replace ncurses' copy. It repeats Ghostty's runtime dependencies because BuildStream filters do not inherit them; review that short list when updating Dakota. The local configuration selects Ghostty through `xdg-terminal-exec`. It imposes no prompt, font or shell framework.

## Apps

At each boot, `flatpak-preinstall.service` runs `flatpak preinstall --system --noninteractive` after the network-online target. It reads `files/system/usr/share/flatpak/preinstall.d/default-apps.preinstall` and uses the Flathub remote declaration supplied by GNOME. Failed attempts retry every 15 minutes, including when the machine starts offline; the service stops retrying after success.

Flatpak tracks preinstalled apps itself and respects manual uninstalls. Changes to the declarations take effect on the next run, including removal of previously managed apps that are no longer declared. There is no separate installation marker or shell installer. Each Flatpak declares its own runtime. Bazaar can manage subsequent Flatpak updates. To retry immediately, run `sudo systemctl restart flatpak-preinstall.service`.

The default Flatpaks are Bazaar, Mission Center, Sushi (`org.gnome.NautilusPreviewer`), Flatseal, Logs and GNOME Firmware. Flatseal reviews and changes Flatpak permissions; Logs reads the systemd journal. GNOME Firmware talks to the host fwupd service. Sushi exports the D-Bus service used by Files for spacebar previews. Its current Flathub build grants read access to the home directory; previews on removable drives or network mounts may need additional permissions.

## Development

Most development happens on the host with tools installed through mise. Apps shipped as Flatpaks are built with Flatpak Builder, so they build and run in the runtime they ship with. Containers are for projects that need exact reproducibility or packages from another distro.

Image composition excludes only debug files and freedesktop-sdk's static library blocklist, so the image keeps the development domain: headers, unversioned `.so` links, pkg-config and GIR files, static libraries, some installed tests, and tools upstream classifies as development files. `core/flatpak-builder.bst` groups Flatpak Builder with the host tools it calls, such as `appstreamcli`, the desktop-file utilities, `patch`, `strip`, `eu-strip` and `eu-elfcompress`. GCC, binutils and pkgconf come from freedesktop-sdk so host builds link against the image's own glibc; mise's compilers bring an older glibc. Meson, CMake, Ninja and Make stay in mise.

Podman is the only container engine. `podman compose` runs the bundled Docker Compose against Podman's API socket. The image enables `podman.socket` for every user so the API starts on demand, and Compose builds use its classic builder through Podman. Dev container tools that support Podman, such as Zed with `use_podman` enabled, use the same path. Distrobox uses its upstream autodetection, which selects Podman, and runs rootless by default for regular users. No image-level Distrobox configuration overrides that choice.

`mise-bootstrap.service` runs at user login, waits up to an hour for NetworkManager to report a connection without holding up the session, and uses the official `https://mise.run` installer to install mise into `~/.local/bin/mise`. The installer selects the release and verifies its download. System accounts are excluded. An existing file at that path skips installation; failures retry every 15 minutes while the user manager is running. A successful installation is left alone on subsequent logins. Removing the binary makes it eligible for installation again; use `systemctl --user mask --now mise-bootstrap.service` to opt out first.

The image supplies Bash activation through `/etc/profile.d/mise.sh` and adds mise and its shims to the desktop session's PATH through `environment.d`. Open a new terminal after installation finishes. Other shells need their own mise activation configuration. To inspect or retry installation, use `journalctl --user -u mise-bootstrap.service` or `systemctl --user restart mise-bootstrap.service`. No tools are installed automatically, and subsequent mise and tool upgrades remain user-managed.

`10-xdg.conf` in `/usr/lib/environment.d` sets the standard XDG base directory defaults for user services and desktop applications. `/etc/profile.d/10-xdg.sh` supplies the same defaults to SSH and text-console login shells. Both fill unset or empty values and preserve existing overrides, including Flatpak search paths. The home defaults are `~/.config`, `~/.local/share`, `~/.local/state` and `~/.cache`; system search defaults are `/etc/xdg` and `/usr/local/share:/usr/share`. These files run before the corresponding mise configuration. `XDG_RUNTIME_DIR` remains session-managed. To override desktop defaults, use a later file such as `~/.config/environment.d/90-local.conf`, then log out and back in. Custom shell overrides belong in the user's shell startup files; environment.d overrides do not automatically carry over to SSH. Non-interactive SSH commands may not read `/etc/profile`.

## Services

`update-ca-trust.service` rebuilds the extracted CA bundles early in every boot. bootc keeps locally changed `/etc` files across upgrades, and adding a local CA with `update-ca-trust` changes those bundles, so without this refresh such systems would keep their old bundles and miss certificate changes from image updates. Local sources in `/etc/pki/ca-trust/source` are preserved.

Tailscale starts without enrollment. Run `sudo tailscale up` after installing. Its machine state belongs in writable `/var`, never in the image definition.

Libvirt uses socket activation and Dakota's dedicated QEMU account settings. QEMU supplies UEFI guest firmware, including a Secure Boot variant, under `/usr/share/qemu` with metadata for libvirt's firmware discovery. The separate `/usr/share/ovmf` package is not included. Existing guests with explicit paths there need their firmware configuration reviewed before an upgrade; preserve their firmware variables when planning a migration. No VM GUI frontend is preinstalled.

The image includes GNOME's fwupd recipe, as Dakota does. `fwupdmgr` checks and applies supported device firmware updates; GNOME Firmware provides the desktop interface as a Flatpak. UEFI capsule updates depend on the machine firmware and access to the installed EFI system partition, so test device detection and staging on physical hardware before relying on them.

## Updates

To inspect updates, stage one manually, or roll back:

```sh
sudo bootc status
sudo bootc upgrade
# Reboot when ready to use the staged deployment.
sudo bootc rollback
```

The definition also enables background bootc staging for the next user-initiated reboot. See [automation](automation.md#setup) for the schedule. Flatpak updates are separate; use Bazaar or `flatpak update`. GNOME sysupdate units remain disabled. User accounts use `systemd-homed` (`systemd-homed.service`, `systemd-homed-activate.service` and `systemd-homed-firstboot.service`). On a fresh install with no regular user yet, `systemd-homed-firstboot` prompts on the console for the first account and adds it to `wheel`, `libvirt` and `dialout`. A `user@.service` pre-start hook (`/usr/libexec/hydatos/ensure-subids`) allocates a 65,536-ID range in `/etc/subuid` and `/etc/subgid` for human accounts that lack one so rootless Podman and Distrobox work with `systemd-homed`. OS updates do not manage a user's mise executable or tools.

## niri session

The desktop session is niri with the Hydatos shell (`hydatos-desktop`). It is built locally under `elements/niri/`: niri, `hydatos-shell`, `wl-clip-persist`, greetd and ReGreet, plus a private Node.js runtime (`core/nodejs.bst`, kept off `PATH` at `/usr/libexec/hydatos/node`) and build-time `pnpm` (`core/pnpm.bst`) using the local `pnpm` BuildStream source plugin (`plugins/sources/pnpm.py`). Everything else comes from Dakota, freedesktop-sdk and GNOME, including `gtk4-layer-shell` (with GIR/typelib data built separately by `niri/gtk4-layer-shell-gir.bst`), `xwayland-satellite` and `xdg-desktop-portal-gnome` for screencasts and file choosers. The niri session starts `oo7-daemon` and `wl-clip-persist` (regular clipboard only, skipping entries tagged with `x-kde-passwordManagerHint`) alongside the shell, and `/etc/xdg/xdg-desktop-portal/niri-portals.conf` configures oo7 as the secret portal. niri 26.04 still requires libdisplay-info older than 0.4, which freedesktop-sdk ships, so a static 0.3 build in its own prefix is linked into niri only; drop it once niri accepts 0.4.

`/etc/niri/config.kdl` includes niri's upstream default configuration from `/usr/share/niri/default-config.kdl`, with its Waybar autostart removed at build time, then sets key repeat to a 500 ms delay and 33 Hz rate, uses the `flat` mouse acceleration profile for external mice, turns off the overview hot corner, skips the shortcut overlay at login, rounds window corners, narrows the gaps between windows to 6 pixels, draws a thin Adwaita-blue focus ring, and binds the Hydatos shell's launcher, lock screen, volume, microphone, media and brightness commands. It also binds Super+E, Ctrl+Alt+T, Alt+F4 and Shift+Print alongside niri's built-in Print, Ctrl+Print and Alt+Print screenshot shortcuts. New accounts also receive `~/.config/niri/config.kdl`, which includes the system file and has commented examples for floating apps, apps that open maximized, mouse speed and monitor layout.

The Hydatos shell runs as `hydatos-shell.service`, started with `niri.service`, using the unit shipped by `hydatos-desktop`. System defaults live in `/etc/xdg/hydatos-shell/settings.jsonc` (pointing `idle.screenOffCommand` at `niri msg action power-off-monitors` and setting the default wallpaper to `/usr/share/backgrounds/hydatos/contours.svg`, alongside `flow.svg` and `current.svg` in the same folder), and can be overridden in `~/.config/hydatos-shell/settings.jsonc`. Lock-screen password checks use `/etc/pam.d/hydatos-shell` via the bundled `hydatos-shell-pam` helper. A GSettings override sets the default window titlebar buttons to maximize and close (omitting minimize, which niri does not have). Apps launched from the shell run in their own systemd user scopes so they survive a shell restart.
