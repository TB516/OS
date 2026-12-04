Experimental x86_64 UEFI installer. Installation and upgrades must still be tested in a VM before treating this as a verified hardware installer. Secure Boot must be disabled.

The installed OS requires an x86-64-v3 CPU, including all AMD Ryzen CPUs and Intel Haswell Core processors or newer. Some Pentium, Celeron and Atom models lack the required instructions. VMs must expose x86-64-v3 CPU features.

Download every `${OS_ID}.iso.part-*` file and both checksum files into an empty directory. GitHub limits individual downloads to less than 2 GiB, so join the parts before flashing:

```sh
sha256sum -c PARTS-SHA256SUMS
cat ${OS_ID}.iso.part-* > ${OS_ID}.iso
sha256sum -c SHA256SUMS
```

Both checksum checks must pass. Restore `${OS_ID}.iso` onto a USB drive using GNOME Disks' **Restore Disk Image** option. This erases the selected USB drive. Boot it in UEFI mode and open **Install ${OS_NAME}**. Installation erases the disk selected in the installer.

The OS payload is included for offline installation. On first boot, a text prompt on the console creates your account before the login screen starts. With an internet connection, the installed system stages updates from `${IMAGE}` for your next reboot. `image-digest.txt` identifies the source image used for this ISO.
