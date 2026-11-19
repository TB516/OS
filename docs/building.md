# Building the OS image

## Requirements

The supplied commands use Podman and mise. Publishing also needs skopeo and registry credentials. The BuildStream runner uses a freedesktop-sdk builder container, pinned by digest in `include/builder-image.txt`. It runs rootless with FUSE and the permissions required for BuildStream's nested sandboxes.

Obtain the builder image before running these commands, or set `BST_IMAGE` to an already installed compatible image. The runner never pulls a container automatically or installs host tools.

For a native BuildStream installation with its source-plugin prerequisites, use:

```sh
bst --config buildstream.conf show oci/image.bst
```

BuildStream 2.6 or later is required. Validation uses 2.8 in the pinned builder container. Native installations also need the `buildstream-plugins` Python package for the Git source used to fetch the plugin junctions, plus source-plugin tools such as `git` and `patch`.

The OS requires an x86-64-v3 CPU, matching Dakota's normal builds to improve artifact-cache reuse. The Dakota junction enables this option and passes it through to GNOME and freedesktop-sdk. Supported CPUs include Intel Haswell Core processors and newer, AMD Excavator and all Ryzen processors. Check the exact model for Pentium, Celeron and Atom CPUs; some newer models lack the required instructions. The build machine also needs x86-64-v3 support because cached tools run during builds. VMs must expose the required CPU features to the guest; the supplied VM runner uses the host CPU.

Artifact reuse still requires matching source revisions, recipes and build dependencies. Local image configuration and components whose inputs differ from upstream need rebuilding. BuildStream retains completed artifacts for later runs.

Before pushing a fix, run a local test of the affected build or packaging step. Graph validation and lint alone are not enough. For changes that retain files in the OS, test composition with the image's exclusions and verify that the resulting files are present and usable. Report any validation that still needs CI or a VM.

## Image settings

Edit `include/image.yml` before building a publishable image:

```yaml
variables:
  image-repository: ghcr.io/YOUR_ACCOUNT/YOUR_IMAGE
  image-ref: '%{image-repository}:latest'
  image-name: Hydatos
  image-id: hydatos
  image-version: '51.0'
  go-arch: amd64
```

Use a lowercase GHCR account and repository. The name, ID and version feed `os-release`; the reference becomes the OCI index annotation. This is the only place the OS name and image repository are set. The Secure Boot boot label, the installer and the ISO filename read the name from `os-release`, and other files use neutral names. The build and installer workflows, the signing policy and the installer's tracking origin all use `image-repository`. Local builds keep the checked-in version. CI replaces it with a `YYYYMMDD.N` version based on the UTC date and that day's published version tags, then publishes the same value as an image tag. Changing `image-repository` publishes to a new GHCR package, which must be made public. Installed systems keep following the old repository until moved with `sudo bootc switch ghcr.io/OWNER/IMAGE:latest`.

## Commands

```sh
# Resolve every build and runtime dependency.
mise run graph

# Inspect the software that actually enters the image.
mise run contents

# Build and export the full OS image.
mise run build
mise run export
```

The OCI layout is exported to `build/image`. Export refuses to replace an existing directory. Move an old export aside before making another one.

BuildStream stores sources and artifacts in the normal user cache. Both public caches are read-only. `buildstream.conf` makes those caches available to junction projects too. The first full build may require substantial downloads and compilation. Graph inspection does not compile components, but it may download the pinned junction sources needed to load their definitions.

The GitHub build workflow uses the same upstream caches. It starts fresh on each run and does not save local artifacts to GitHub Actions caches. It limits compilation to one element at a time with four jobs and skips storing build trees to reduce runner resource use. Build output remains available in the workflow logs.

For test publication, log in to GHCR and use the same reference configured for that build:

```sh
skopeo login ghcr.io
mise run publish ghcr.io/YOUR_ACCOUNT/YOUR_IMAGE:latest
```

`mise run publish` pushes the exported image without signing or splitting it into reusable layers. Installed systems reject unsigned updates from the image repository, so do not use this command to replace its release tags. The GitHub build workflow publishes signed, layered images on pushes to `main`. See [automation](automation.md) for signing, dependency update PRs and repository setup.

## Dependency ownership

`elements/dakota.bst` pins a commit on Dakota's `testing` branch and is the only base pin. Dakota's rolling `next` branch follows GNOME's development branch and is not used. Dakota owns the GNOME and freedesktop-sdk junctions, including their patch queues and overrides, so our artifacts match the ones Dakota's CI pushes to the Bluefin cache. Local elements refer to them as `dakota.bst:gnome-build-meta.bst:…` and `dakota.bst:freedesktop-sdk.bst:…`. Our junction settings override the GNOME apps list, os-release and boot modules inside Dakota's GNOME junction. Dakota and GNOME share the top-level plugin junctions. The freedesktop-sdk project's internal plugins retain their upstream isolation.

The graph therefore includes Dakota's GNOME-level choices: its Plymouth theme, bootc, Mesa and ffmpeg builds, initramfs modules and dnsmasq fix. Review those when updating the Dakota pin. Normal builds use the committed refs, not the tips of the tracking branches. Use upstream kernel, graphics, firmware and memory defaults, and add overrides only for a demonstrated requirement.

Local stacks own the session, native application selection, boot configuration and image assembly. Files and Disks are native applications in the OS. The runtime omits GNOME Software, native Papers and Sushi, Tour, GNOME user documentation, and Dakota's aggregate configuration. Sushi is installed as a Flatpak for file previews; PDF thumbnails are not included.

Settings, initial setup and the SDK platform use their upstream recipes. Parental controls and the Yelp Help viewer remain included to avoid maintaining custom recipes for these optional components.

Dakota supplies Ghostty, xdg-terminal-exec, Tailscale, virtualization, the kernel and modules, and three small network/audio/disk integration fixes. Its gaming kernel, swap changes and Homebrew stack are not selected.

The kernel is Dakota's regular freedesktop-sdk-derived kernel, imported from its published OCI image by `core/dakota-boot.bst`. The Dakota junction's GNOME override selects that import for both the OS and its initramfs. The import preserves module files without stripping them and discards Dakota's initramfs; GNOME builds a new initramfs from the imported modules and this OS's userspace. Local configuration sets zram to the smaller of RAM size and 8 GiB and disables zswap to avoid double compression. The same import supplies Dakota-signed systemd-boot and fwupd EFI loaders, Fedora shim/MokManager and Dakota's public certificate. Dakota's upstream enrollment tool and EFI maintenance service are selected separately; no local signing key is used.

The OCI source follows Dakota's regular `testing` image and pins an amd64 manifest digest. Renovate updates that digest independently of the Dakota recipe pin in `elements/dakota.bst`. Fetching it downloads the whole Dakota image, but only the kernel/modules and signed boot payload enter the imported artifact. BuildStream caches the source and the small extracted artifact locally. No Dakota application defaults are imported, and no kernel compilation or private signing key is needed.

The pinned BuildStream docker source needs `patches/buildstream-plugins/docker-oci-zstd.patch` to accept zstd layers and manifests whose media type is supplied only by the HTTP header. It also accepts and writes the standard `sha256:` digest prefix so Renovate can manage the pin directly. Python 3.14 or later is required for zstd extraction; the pinned builder provides it. Remove this patch once the upstream plugin supports these formats and the prefixed digest syntax.

The import verifies kernel and EFI signatures against the certificate from that image, requires signed modules and checks the kernel's security capabilities/default LSMs. It fails rather than silently accepting an unsigned update. Lockdown and disabled kexec come from Dakota's recipes; local boot arguments enable Intel IOMMU and disable IOMMU passthrough. See [Secure Boot](secure-boot.md) for enrollment.

BuildStream extracts Docker Compose from the official `docker.io/docker/compose-bin` image, pinned to its Linux amd64 manifest digest. It is installed as `/usr/libexec/docker/cli-plugins/docker-compose`, one of the paths `podman compose` checks for a provider, so it is not on PATH. The mise binary lives in each user's home directory and is not part of the image or Renovate's dependencies.

`mise-bootstrap.service` runs at user login and uses the official `https://mise.run` installer to install mise into `~/.local/bin/mise`. The installer selects the release and verifies its download. System accounts are excluded. An existing file at that path skips installation; failures retry every 15 minutes while the user manager is running. A successful installation is left alone on subsequent logins. Removing the binary makes it eligible for installation again; use `systemctl --user mask --now mise-bootstrap.service` to opt out first.

The image supplies Bash activation through `/etc/profile.d/mise.sh` and adds mise and its shims to the desktop session's PATH through `environment.d`. Open a new terminal after installation finishes. Other shells need their own mise activation configuration. To inspect or retry installation, use `journalctl --user -u mise-bootstrap.service` or `systemctl --user restart mise-bootstrap.service`. No tools are installed automatically, and subsequent mise and tool upgrades remain user-managed.

`10-xdg.conf` in `/usr/lib/environment.d` sets the standard XDG base directory defaults for user services and desktop applications. `/etc/profile.d/10-xdg.sh` supplies the same defaults to SSH and text-console login shells. Both fill unset or empty values and preserve existing overrides, including Flatpak search paths. The home defaults are `~/.config`, `~/.local/share`, `~/.local/state` and `~/.cache`; system search defaults are `/etc/xdg` and `/usr/local/share:/usr/share`. These files run before the corresponding mise configuration. `XDG_RUNTIME_DIR` remains session-managed. To override desktop defaults, use a later file such as `~/.config/environment.d/90-local.conf`, then log out and back in. Custom shell overrides belong in the user's shell startup files; environment.d overrides do not automatically carry over to SSH. Non-interactive SSH commands may not read `/etc/profile`.

## Desktop behavior

Alt+Tab switches between individual windows, while Super+Tab switches between applications, matching Dakota. Super+E opens the home folder in Files. Dash to Dock, AppIndicator tray icons and Custom Command Menu are installed from the pinned Dakota recipes and enabled by default. The menu sits at the top left and opens About, System Monitor, Settings, Home, Bazaar, Extension Manager and the terminal. Its entries live in the local dconf database because the extension loads its own bundled schemas. Dakota's menu recipe also installs distro dconf snippets, but this image's profile only reads the local database.

Bazaar Companion is also installed and enabled by default. It adds App Details and Uninstall actions to Flatpak application menus, with App Details opening Bazaar. The image reuses Dakota's pinned extension and updates the uninstall dialog for GNOME 51's layout API, then adds 51 to its supported-version metadata.

Gradia Capture is installed and enabled using Dakota's pinned build with GNOME 51 added to its metadata. It adds screenshot annotations; installing Gradia from Bazaar also enables its editor and OCR integration.

These defaults do not replace saved user settings after a rebase. If needed, enable the extensions in Extension Manager and reset the relevant shortcuts in Settings. The Home shortcut can also be restored with `gsettings reset org.gnome.settings-daemon.plugins.media-keys home`, and `gsettings reset org.gnome.shell enabled-extensions` replaces your saved enabled-extension list with this image's defaults. Saved menu customizations take precedence too.

Ghostty is the preferred terminal, including Ctrl+Alt+T. The build installs its resources through Dakota's full Ghostty recipe. A local filter preserves that cached artifact and permits its bundled `terminfo/g/ghostty` entry to replace ncurses' copy. It repeats Ghostty's runtime dependencies because BuildStream filters do not inherit them; review that short list when updating Dakota. The local configuration adds terminal selection, GNOME defaults and an editable dconf shortcut. It imposes no prompt, font or shell framework.

Podman is the only container engine. `podman compose` runs the bundled Docker Compose against Podman's API socket. The image enables `podman.socket` for every user so the API starts on demand, and Compose builds use its classic builder through Podman. Dev container tools that support Podman, such as Zed with `use_podman` enabled, use the same path. Distrobox uses its upstream autodetection, which selects Podman, and runs rootless by default for regular users. No image-level Distrobox configuration overrides that choice.

Image composition excludes only debug files and freedesktop-sdk's static library blocklist, so the image keeps the development domain: headers, unversioned `.so` links, pkg-config and GIR files, static libraries, some installed tests, and tools upstream classifies as development files. `core/flatpak-builder.bst` groups Flatpak Builder with the host tools it calls, such as `appstreamcli`, the desktop-file utilities, `patch`, `strip`, `eu-strip` and `eu-elfcompress`. GCC, binutils and pkgconf come from freedesktop-sdk so host builds link against the image's own glibc; mise's compilers bring an older glibc. Meson, CMake, Ninja and Make stay in mise.

`patches/dakota/initramfs-firmware.patch` adds a patch to Dakota's GNOME patch queue that puts firmware requested by built-in kernel drivers into the initramfs. Those drivers load before the root filesystem is mounted, but GNOME's initramfs generator only looked for `.xz` firmware while freedesktop-sdk ships `.zst` or uncompressed files. It also adds `wireless-regdb-bin` to the initramfs. Built-in cfg80211 reads `regulatory.db` once at boot and never retries, so without it Wi-Fi stayed on the restrictive world regulatory domain. Remove the patch when upstream fixes the lookup and dependency.

Python's bundled certifi list is temporarily replaced with a link to the system list. freedesktop-sdk's `ca-certificates` has dropped the `emSign ECC Root CA - G3` and `Comodo AAA Services root` certificates after the eMudhra intermediate key compromise, but its certifi still trusts them. Remove the link once its certifi is 2026.10.19 or newer.

`update-ca-trust.service` rebuilds the extracted CA bundles early in every boot. bootc keeps locally changed `/etc` files across upgrades, and adding a local CA with `update-ca-trust` changes those bundles, so without this refresh such systems would keep their old bundles and miss certificate changes from image updates. Local sources in `/etc/pki/ca-trust/source` are preserved.

Tailscale starts without enrollment. Run `sudo tailscale up` after installing. Its machine state belongs in writable `/var`, never in the image definition.

Libvirt uses socket activation and Dakota's dedicated QEMU account settings. QEMU supplies UEFI guest firmware, including a Secure Boot variant, under `/usr/share/qemu` with metadata for libvirt's firmware discovery. The separate `/usr/share/ovmf` package is not included. Existing guests with explicit paths there need their firmware configuration reviewed before an upgrade; preserve their firmware variables when planning a migration. No VM GUI frontend is preinstalled.

The image includes GNOME's fwupd recipe, as Dakota does. `fwupdmgr` checks and applies supported device firmware updates; GNOME Firmware provides the desktop interface as a Flatpak. UEFI capsule updates depend on the machine firmware and access to the installed EFI system partition, so test device detection and staging on physical hardware before relying on them.

At each boot, `flatpak-preinstall.service` runs `flatpak preinstall --system --noninteractive` after the network-online target. It reads `files/system/usr/share/flatpak/preinstall.d/default-apps.preinstall` and uses the Flathub remote declaration supplied by GNOME. Failed attempts retry every 15 minutes, including when the machine starts offline; the service stops retrying after success.

Flatpak tracks preinstalled apps itself and respects manual uninstalls. Changes to the declarations take effect on the next run, including removal of previously managed apps that are no longer declared. There is no separate installation marker or shell installer. Each Flatpak declares its own runtime. Bazaar can manage subsequent Flatpak updates. To retry immediately, run `sudo systemctl restart flatpak-preinstall.service`.

The default Flatpaks are Bazaar, Mission Center, Sushi (`org.gnome.NautilusPreviewer`), Extension Manager, Refine, Flatseal, Logs and GNOME Firmware. Extension Manager manages GNOME Shell extensions; Refine exposes GNOME settings and experimental features; Flatseal reviews and changes Flatpak permissions; Logs reads the systemd journal. GNOME Firmware talks to the host fwupd service. Sushi exports the D-Bus service used by Files for spacebar previews. Its current Flathub build grants read access to the home directory; previews on removable drives or network mounts may need additional permissions.

To inspect updates, stage one manually, or roll back:

```sh
sudo bootc status
sudo bootc upgrade
# Reboot when ready to use the staged deployment.
sudo bootc rollback
```

The definition also enables background bootc staging for the next user-initiated reboot. See [automation](automation.md#setup) for the schedule. Flatpak updates are separate; use Bazaar or `flatpak update`. GNOME sysupdate units remain disabled. The image also disables homed's main, activation and first-boot services for conventional account creation. The first-boot service must be disabled explicitly because its `Also=` setting can re-enable homed when presets are applied. OS updates do not manage a user's mise executable or tools.

### Experimental niri session

GDM also offers a niri session using the Noctalia shell. It is built locally under `elements/niri/`: niri and Noctalia, plus libsodium, sdbus-c++, libqalculate, md4c, nlohmann-json and the stb image headers, which Noctalia needs and freedesktop-sdk lacks. Everything else comes from freedesktop-sdk and GNOME, including xwayland-satellite and the GNOME portal that niri uses for screencasts and file choosers. GNOME 51 replaces gnome-keyring with oo7, so the niri session starts `oo7-daemon` itself, as `gnome-session.target` does, and `/etc/xdg/xdg-desktop-portal/niri-portals.conf` prefers oo7's portal for secrets. Noctalia is built without jemalloc. niri 26.04 still requires libdisplay-info older than 0.4, which freedesktop-sdk ships, so a static 0.3 build in its own prefix is linked into niri only; drop it once niri accepts 0.4.

`/etc/niri/config.kdl` includes niri's upstream default configuration from `/usr/share/niri/default-config.kdl`, with its Waybar autostart removed at build time, then makes focus follow the mouse (and the mouse follow keyboard focus) so popups open on the monitor in use, matches GNOME's key repeat timing, skips the shortcut overlay at login, rounds window corners, narrows the gaps between windows to 6 pixels, draws a thin Adwaita-blue focus ring, floats Noctalia's Settings window, and binds Noctalia's launcher, quick settings and lock screen. It also carries over the GNOME session's Super+E, Ctrl+Alt+T and Alt+F4 shortcuts, and binds Print, Shift+Print and Alt+Print to Noctalia's screenshot tool, with Print opening its annotation editor like Gradia Capture does in GNOME. A Screenshot entry in the app launcher starts the same area capture; it is hidden in GNOME, which has its own. New accounts also receive `~/.config/niri/config.kdl`, which includes the system file and has commented examples for more floating apps, apps that open maximized, mouse speed and monitor layout. Noctalia's launcher entry opens its Settings window and is hidden in GNOME, where it would start a second shell. New accounts receive `~/.config/noctalia/config.toml` from `/etc/skel`. It selects the Adwaita-colored community palette, Adwaita Sans, a flat full-width bar with a GNOME-like set of widgets, the simple launcher, and saving screenshots to `~/Pictures/Screenshots`, and skips Noctalia's first-run wizard, which would save its own palette over these choices. Accounts created before this file existed keep Noctalia's own defaults. Noctalia 5.5.0 does not read system defaults yet; its next release loads them from `/etc/xdg/noctalia/`, which can then replace the skeleton copy. The community palette is downloaded on first use, so an offline first login falls back to Noctalia's own palette.

Noctalia runs as `noctalia.service`, started with `niri.service`, using the unit Noctalia ships. It can ignore SIGTERM once the screen has been locked ([noctalia#4652](https://github.com/noctalia-dev/noctalia/issues/4652)), so a drop-in stops it after 5 seconds; otherwise logout waits 90 seconds, and logging back in during that time starts a session without the shell. Apps launched from Noctalia run as their own services, as Noctalia recommends, so they survive a restart of its service.

Noctalia sets GNOME's light/dark preference, and any app theme templates enabled in its settings rewrite those apps' config files. Both carry over to the GNOME session for the same user, so try it with a separate account.

Renovate does not update these elements. Run `./scripts/bst source track` on them after changing a `track` value; niri's crate list comes from its `Cargo.lock`.

## Boot and installation

The OCI recipe carries the kernel, initramfs, bootc integration, systemd boot files and Btrfs tools. It prepares users, service presets, library caches and image metadata before packaging.

The pinned freedesktop-sdk OCI builder copies its layer before closing the tar archive. The local image command wraps layer creation to close the archive before upstream hashes and copies it. Without the closing blocks, bootc's composefs importer fails with `Unexpected EOF in splitstream` at the final directory. Remove this workaround when the pinned builder closes the tar before hashing it.

Image assembly also creates `/dev`, `/proc` and `/sys` explicitly. BuildStream's virtual filesystem mounts do not supply artifact directories, and systemd cannot switch to an immutable root that lacks these mount points.

The install defaults select `bootloader = "systemd"` and Btrfs. Dakota's current default is XFS, which is why this small configuration is local. A bootc installation must explicitly select `--composefs-backend`; the inherited OSTree `prepare-root.conf` is not a substitute for that option.

See [VM notes](vm.md) for the local test disk and the [installer guide](installer.md) for ISO releases.

## Upstream references

- [Dakota](https://github.com/projectbluefin/dakota)
- [GNOME build metadata](https://gitlab.gnome.org/GNOME/gnome-build-meta)
- [Docker Compose](https://github.com/docker/compose)
- [mise installation](https://mise.jdx.dev/installing-mise.html)

The image assembly follows the Dakota recipes, and the GNOME recipes Dakota selects, at the pinned revision. The shared plugin junctions follow upstream release tags, independently of Dakota. Upstream components retain their own licenses.
