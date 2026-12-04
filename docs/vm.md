# Local VM testing

The installed test disk lives at `build/vm/os.raw`. Open it with:

```sh
mise run vm
```

This needs an existing QEMU installation with KVM access and its GTK display backend. `VM_DISPLAY=none mise run vm` runs without a window. The runner uses four virtual CPUs, 8 GiB RAM, a virtio display and user-mode networking. It boots the disk's own kernel through UEFI and systemd-boot. Q35's System Management Mode and protected flash support the bundled Secure Boot firmware; enforcement still depends on enrolled keys and the firmware's Secure Boot setting.

A direct install has no account initially; on first boot, `systemd-homed-firstboot` prompts on the console to create the first `systemd-homed` user (with `wheel`, `libvirt` and `dialout`). You can also press Enter at that prompt to skip it (or pass `systemd.firstboot=no`) and create an account from the root debug shell described below with `homectl create tester --member-of=wheel,libvirt,dialout`. Shut down from the desktop before starting another QEMU process against the same disk.

The VM directory is ignored by Git and is not included in a fresh checkout. `mise run vm` opens an already installed disk; it does not build or install the OS. Re-exporting `build/image` also does not update this disk.

The runner uses the firmware copies in `build/vm`, so an OS update does not replace a test VM's firmware or enrollment state. Do not reuse a variables file with a different firmware build. The bundled template has no enrolled platform keys, so a new VM starts in Setup Mode with Secure Boot disabled.

## Installing a test disk

A disposable helper VM lets bootc partition a virtual disk without host root access. All disks are ordinary files under `build/vm`.

1. Extract the OCI image's uncompressed layer into a temporary root using `podman unshare tar`, preserving ownership and extended attributes. Obtain the layer filename from the OCI index and manifest.
2. Copy its matching kernel into the VM directory. Copy QEMU's bundled `usr/share/qemu/edk2-x86_64-secure-code.fd` to `build/vm/OVMF_CODE.fd` and `usr/share/qemu/edk2-i386-vars.fd` to `build/vm/OVMF_VARS.fd`. Despite its name, the variables template also serves the x86-64 firmware. Keep this variables copy writable and preserve it for subsequent boots.
3. Add a temporary installer service to the extracted root, then populate a 24 GiB ext4 file with `podman unshare mkfs.ext4 -b 4096 -d ROOTFS installer.raw`.
4. Create a separate 48 GiB sparse `os.raw`. Boot the helper's matching kernel with the ext4 image as `/dev/vda`, the target as `/dev/vdb`, and `build/image` shared read-only using QEMU's 9p transport. Use KVM with `-cpu host` on an x86-64-v3 host so the helper can run the OS userspace.
5. Mount the share at `/run/image` and run the following **inside that helper VM**, where `/dev/vdb` is the disposable target disk:

```sh
bootc install to-disk /dev/vdb --wipe \
  --composefs-backend --filesystem btrfs --bootloader systemd \
  --generic-image --source-imgref oci:/run/image \
  --target-imgref localhost/os:dev --skip-fetch-check \
  --karg console=ttyS0,115200 --karg systemd.debug_shell=ttyS1
```

After installation, shut down the helper and boot `os.raw` alone with `mise run vm`. The target disk has no dependency on the helper root or the OCI share.

The local origin is a placeholder. Testing upgrades requires selecting a reachable published image, such as the image repository's `latest` tag, as the bootc origin. `--skip-fetch-check` is needed for an unpublished local image.

## Test access and evidence

The test disk has a root debug shell on its second serial port, exposed through `build/vm/debug.sock`. This kernel argument is supplied at VM installation time. QMP is available at `build/vm/qmp.sock`, and serial output goes to `build/vm/desktop-serial.log`.

The runner forwards host `127.0.0.1:2222` to guest port 22. The image has no enabled SSH server, so start a temporary one inside the VM when needed.

Test credentials, screenshots, install logs and command results remain under the ignored `build/vm` directory. The VM presents a virtual sound card, but its QEMU audio backend discards output.
