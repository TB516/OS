# Installer releases

## Create an installer

1. Push the project to GitHub and let **Build OS** publish the image repository set in `include/image.yml`. Make the GHCR package public so installed systems can fetch updates without credentials.
2. Open **Actions → Build installer ISO → Run workflow**, using `main`.
3. Download the resulting installer prerelease from **Releases**. Follow its instructions to join the numbered ISO parts, verify the checksums and restore the ISO to a USB drive with GNOME Disks.

No extra secret is needed; image pulls and release uploads use the workflow token.

Each invocation creates a separate prerelease named `installer-<run-id>-<attempt>`. Files are split into 1900 MiB parts because GitHub release assets must be smaller than 2 GiB. `SHA256SUMS` checks the reconstructed ISO, `PARTS-SHA256SUMS` checks the downloads, and `image-digest.txt` records the published source image.

## Implementation

The workflow checks out a pinned revision of [Dakota's ISO builder](https://github.com/projectbluefin/dakota-iso). Renovate tracks that revision. We reuse its live Containerfile, squashfs builder and UEFI ISO assembler without copying those implementations into this project.

`installer/os/` supplies the image catalog and installer recipe. Its `configure-live.d.sh` hook runs inside the live environment, which is built from the OS image, and adds the OS name from `os-release` and the pulled image reference to the catalog, recipe and installer launcher. It also logs the live user in through greetd, because Dakota's setup configures GDM autologin and this image has no GDM. The workflow also reads `os-release` from the pulled image to name the ISO, its release and the download instructions in `installer/release-notes.md`. The workflow supplies both upstream image-reference files using our single image; upstream's `nvidia_imgref` name does not imply a second OS edition. It generates the installer's Flatpak app list from `files/system/usr/share/flatpak/preinstall.d/default-apps.preinstall`, so the default app selection is maintained in one place.

The live environment and offline payload use the pulled `latest` image. Installation selects systemd-boot, composefs and Btrfs. The installer's account step creates the first account, which can use `sudo`. The installer adds that account to `wheel`, `docker`, `incus-admin`, `libvirt` and `dialout`, and `useradd` fails if any of those groups is missing. `docker` and `incus-admin` are not used by this image, so `files/system/usr/lib/sysusers.d/installer-groups.conf` creates them empty. This handles first-boot account creation until systemd-homed is used. Installed systems track the image repository's `latest` tag for subsequent updates. Rebuilding the ISO on each OS update is unnecessary.

The upstream builder adjusts install configuration and repackages the offline payload, so the direct bootc VM install does not test this path. See [validation notes](validation.md) for what has been tested.
