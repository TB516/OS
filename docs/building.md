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

`patches/dakota/initramfs-firmware.patch` adds a patch to Dakota's GNOME patch queue that puts firmware requested by built-in kernel drivers into the initramfs. Those drivers load before the root filesystem is mounted, but GNOME's initramfs generator only looked for `.xz` firmware while freedesktop-sdk ships `.zst` or uncompressed files. It also adds `wireless-regdb-bin` to the initramfs. Built-in cfg80211 reads `regulatory.db` once at boot and never retries, so without it Wi-Fi stayed on the restrictive world regulatory domain. Remove the patch when upstream fixes the lookup and dependency.

`patches/dakota/gtk4-layer-shell-introspection.patch` builds Dakota's gtk4-layer-shell with GObject introspection, so the image ships `Gtk4LayerShell-1.0` and `Gtk4SessionLock-1.0` GIR files and typelibs. The shell's runtime, GTKX, generates its bindings from `/usr/share/gir-1.0/Gtk4LayerShell-1.0.gir`. Changing the element rebuilds Ghostty, which links it. Remove the patch when upstream enables introspection.

Python's bundled certifi list is temporarily replaced with a link to the system list. freedesktop-sdk's `ca-certificates` has dropped the `emSign ECC Root CA - G3` and `Comodo AAA Services root` certificates after the eMudhra intermediate key compromise, but its certifi still trusts them. Remove the link once its certifi is 2026.10.19 or newer.

The niri session's elements live under `elements/niri/`. Renovate does not update them. Run `./scripts/bst source track` on them after changing a `track` value; niri's crate list comes from its `Cargo.lock`.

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
