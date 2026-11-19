# What's in the OS

How the installed system behaves and what it includes. See the [build guide](building.md) for how the image is built.

## Desktop

Alt+Tab switches between individual windows, while Super+Tab switches between applications, matching Dakota. Super+E opens the home folder in Files. Dash to Dock, AppIndicator tray icons and Custom Command Menu are installed from the pinned Dakota recipes and enabled by default. The menu sits at the top left and opens About, System Monitor, Settings, Home, Bazaar, Extension Manager and the terminal. Its entries live in the local dconf database because the extension loads its own bundled schemas. Dakota's menu recipe also installs distro dconf snippets, but this image's profile only reads the local database.

Bazaar Companion is also installed and enabled by default. It adds App Details and Uninstall actions to Flatpak application menus, with App Details opening Bazaar. The image reuses Dakota's pinned extension and updates the uninstall dialog for GNOME 51's layout API, then adds 51 to its supported-version metadata.

Gradia Capture is installed and enabled using Dakota's pinned build with GNOME 51 added to its metadata. It adds screenshot annotations; installing Gradia from Bazaar also enables its editor and OCR integration.

These defaults do not replace saved user settings after a rebase. If needed, enable the extensions in Extension Manager and reset the relevant shortcuts in Settings. The Home shortcut can also be restored with `gsettings reset org.gnome.settings-daemon.plugins.media-keys home`, and `gsettings reset org.gnome.shell enabled-extensions` replaces your saved enabled-extension list with this image's defaults. Saved menu customizations take precedence too.

Ghostty is the preferred terminal, including Ctrl+Alt+T. The build installs its resources through Dakota's full Ghostty recipe. A local filter preserves that cached artifact and permits its bundled `terminfo/g/ghostty` entry to replace ncurses' copy. It repeats Ghostty's runtime dependencies because BuildStream filters do not inherit them; review that short list when updating Dakota. The local configuration adds terminal selection, GNOME defaults and an editable dconf shortcut. It imposes no prompt, font or shell framework.

## Apps

At each boot, `flatpak-preinstall.service` runs `flatpak preinstall --system --noninteractive` after the network-online target. It reads `files/system/usr/share/flatpak/preinstall.d/default-apps.preinstall` and uses the Flathub remote declaration supplied by GNOME. Failed attempts retry every 15 minutes, including when the machine starts offline; the service stops retrying after success.

Flatpak tracks preinstalled apps itself and respects manual uninstalls. Changes to the declarations take effect on the next run, including removal of previously managed apps that are no longer declared. There is no separate installation marker or shell installer. Each Flatpak declares its own runtime. Bazaar can manage subsequent Flatpak updates. To retry immediately, run `sudo systemctl restart flatpak-preinstall.service`.

The default Flatpaks are Bazaar, Mission Center, Sushi (`org.gnome.NautilusPreviewer`), Extension Manager, Refine, Flatseal, Logs and GNOME Firmware. Extension Manager manages GNOME Shell extensions; Refine exposes GNOME settings and experimental features; Flatseal reviews and changes Flatpak permissions; Logs reads the systemd journal. GNOME Firmware talks to the host fwupd service. Sushi exports the D-Bus service used by Files for spacebar previews. Its current Flathub build grants read access to the home directory; previews on removable drives or network mounts may need additional permissions.

## Development

Most development happens on the host with tools installed through mise. Apps shipped as Flatpaks are built with Flatpak Builder, so they build and run in the runtime they ship with. Containers are for projects that need exact reproducibility or packages from another distro.

Image composition excludes only debug files and freedesktop-sdk's static library blocklist, so the image keeps the development domain: headers, unversioned `.so` links, pkg-config and GIR files, static libraries, some installed tests, and tools upstream classifies as development files. `core/flatpak-builder.bst` groups Flatpak Builder with the host tools it calls, such as `appstreamcli`, the desktop-file utilities, `patch`, `strip`, `eu-strip` and `eu-elfcompress`. GCC, binutils and pkgconf come from freedesktop-sdk so host builds link against the image's own glibc; mise's compilers bring an older glibc. Meson, CMake, Ninja and Make stay in mise.

Podman is the only container engine. `podman compose` runs the bundled Docker Compose against Podman's API socket. The image enables `podman.socket` for every user so the API starts on demand, and Compose builds use its classic builder through Podman. Dev container tools that support Podman, such as Zed with `use_podman` enabled, use the same path. Distrobox uses its upstream autodetection, which selects Podman, and runs rootless by default for regular users. No image-level Distrobox configuration overrides that choice.

`mise-bootstrap.service` runs at user login and uses the official `https://mise.run` installer to install mise into `~/.local/bin/mise`. The installer selects the release and verifies its download. System accounts are excluded. An existing file at that path skips installation; failures retry every 15 minutes while the user manager is running. A successful installation is left alone on subsequent logins. Removing the binary makes it eligible for installation again; use `systemctl --user mask --now mise-bootstrap.service` to opt out first.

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

The definition also enables background bootc staging for the next user-initiated reboot. See [automation](automation.md#setup) for the schedule. Flatpak updates are separate; use Bazaar or `flatpak update`. GNOME sysupdate units remain disabled. The image also disables homed's main, activation and first-boot services for conventional account creation. The first-boot service must be disabled explicitly because its `Also=` setting can re-enable homed when presets are applied. OS updates do not manage a user's mise executable or tools.

## Experimental niri session

GDM also offers a niri session using the Noctalia shell. It is built locally under `elements/niri/`: niri and Noctalia, plus libsodium, sdbus-c++, libqalculate, md4c, nlohmann-json and the stb image headers, which Noctalia needs and freedesktop-sdk lacks. Everything else comes from freedesktop-sdk and GNOME, including xwayland-satellite and the GNOME portal that niri uses for screencasts and file choosers. GNOME 51 replaces gnome-keyring with oo7, so the niri session starts `oo7-daemon` itself, as `gnome-session.target` does, and `/etc/xdg/xdg-desktop-portal/niri-portals.conf` prefers oo7's portal for secrets. Noctalia is built without jemalloc. niri 26.04 still requires libdisplay-info older than 0.4, which freedesktop-sdk ships, so a static 0.3 build in its own prefix is linked into niri only; drop it once niri accepts 0.4.

`/etc/niri/config.kdl` includes niri's upstream default configuration from `/usr/share/niri/default-config.kdl`, with its Waybar autostart removed at build time, then makes focus follow the mouse (and the mouse follow keyboard focus) so popups open on the monitor in use, matches GNOME's key repeat timing, skips the shortcut overlay at login, rounds window corners, narrows the gaps between windows to 6 pixels, draws a thin Adwaita-blue focus ring, floats Noctalia's Settings window, and binds Noctalia's launcher, quick settings and lock screen. It also carries over the GNOME session's Super+E, Ctrl+Alt+T and Alt+F4 shortcuts, and binds Print, Shift+Print and Alt+Print to Noctalia's screenshot tool, with Print opening its annotation editor like Gradia Capture does in GNOME. A Screenshot entry in the app launcher starts the same area capture; it is hidden in GNOME, which has its own. New accounts also receive `~/.config/niri/config.kdl`, which includes the system file and has commented examples for more floating apps, apps that open maximized, mouse speed and monitor layout. Noctalia's launcher entry opens its Settings window and is hidden in GNOME, where it would start a second shell. New accounts receive `~/.config/noctalia/config.toml` from `/etc/skel`. It selects the Adwaita-colored community palette, Adwaita Sans, a flat full-width bar with a GNOME-like set of widgets, the simple launcher, and saving screenshots to `~/Pictures/Screenshots`, and skips Noctalia's first-run wizard, which would save its own palette over these choices. Accounts created before this file existed keep Noctalia's own defaults. Noctalia 5.5.0 does not read system defaults yet; its next release loads them from `/etc/xdg/noctalia/`, which can then replace the skeleton copy. The community palette is downloaded on first use, so an offline first login falls back to Noctalia's own palette.

Noctalia runs as `noctalia.service`, started with `niri.service`, using the unit Noctalia ships. It can ignore SIGTERM once the screen has been locked ([noctalia#4652](https://github.com/noctalia-dev/noctalia/issues/4652)), so a drop-in stops it after 5 seconds; otherwise logout waits 90 seconds, and logging back in during that time starts a session without the shell. Apps launched from Noctalia run as their own services, as Noctalia recommends, so they survive a restart of its service.

Noctalia sets GNOME's light/dark preference, and any app theme templates enabled in its settings rewrite those apps' config files. Both carry over to the GNOME session for the same user, so try it with a separate account.
