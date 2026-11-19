# Hydatos

A GNOME 51 desktop built on freedesktop-sdk 26.08. The system image uses bootc, systemd-boot and Btrfs. Desktop applications come primarily from Flathub.

An x86-64-v3 CPU is required, including all AMD Ryzen CPUs and Intel Haswell Core processors or newer. See the [CPU requirements](docs/building.md#requirements) for model exceptions and VM setup.

An experimental niri session with the Noctalia shell can be chosen from the gear menu on the login screen. It shares settings like dark mode with GNOME, so try it with a separate user account. See [the niri session notes](docs/system.md#experimental-niri-session).

The OS includes native Ghostty, Podman with Compose support, Distrobox, Tailscale, and QEMU/libvirt. Bazaar installs as a Flatpak after the first boot with an internet connection.

For development tools, [mise](https://mise.jdx.dev/getting-started.html) installs in your user account automatically after login with an internet connection. Open a new terminal once installation finishes. It updates independently through `mise self-update`; `mise upgrade` updates the tools it manages.

The image also includes the development files for its system libraries, such as headers, pkg-config files and GObject introspection data, along with GCC, binutils and pkg-config. Native code can build against those libraries directly, including Rust crates that bind to C libraries. Build tools like Meson, CMake and Ninja come from mise.

The image builds, boots to GNOME in a VM and runs as a daily desktop on physical hardware. Desktop apps, containers and persistence across reboot have been tested. Installer releases are available and have installed the OS on physical hardware. See the [installer guide](docs/installer.md) for creating a release and preparing a USB drive.

Secure Boot works with Dakota's signing key in VMs and on physical hardware. See the [Secure Boot guide](docs/secure-boot.md) for enrollment.

To inspect or build it with the project's BuildStream container:

```sh
mise run graph
mise run build
mise run export
```

Every build includes the full OS. `mise run export` writes its OCI layout to `build/image`. See [what's in the OS](docs/system.md) for how the installed system behaves, the [build guide](docs/building.md) for requirements, image naming and publishing, [VM notes](docs/vm.md) for opening the local test disk, and [validation notes](docs/validation.md) for what has been checked and what remains.
