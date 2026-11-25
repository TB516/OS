kind: filter
description: GNOME Disks without GNOME Settings Daemon

build-depends:
- dakota.bst:gnome-build-meta.bst:core/gnome-disk-utility.bst

# A filter does not inherit the parent artifact's runtime dependencies. This
# repeats Disks' own list without GNOME Settings Daemon, which it only needs
# for a notification helper that starts in GNOME sessions. libcanberra is
# added explicitly because gnome-disks links against libcanberra-gtk3 and
# upstream only got it through GNOME Settings Daemon.
runtime-depends:
- dakota.bst:freedesktop-sdk.bst:public-stacks/runtime-minimal.bst
- dakota.bst:freedesktop-sdk.bst:components/pwquality.bst
- dakota.bst:gnome-build-meta.bst:core-deps/libcanberra.bst
- dakota.bst:gnome-build-meta.bst:core-deps/libdvdread.bst
- dakota.bst:gnome-build-meta.bst:sdk/glib.bst
- dakota.bst:gnome-build-meta.bst:sdk/gtk+-3.bst
- dakota.bst:gnome-build-meta.bst:core-deps/libhandy.bst
- dakota.bst:gnome-build-meta.bst:core-deps/udisks2.bst
- dakota.bst:gnome-build-meta.bst:sdk/libsecret.bst
- dakota.bst:gnome-build-meta.bst:sdk/adwaita-icon-theme.bst

config:
  include-orphans: true
  pass-integration: true

public:
  bst:
    integration-commands:
    # Drop the GNOME Settings Daemon notification helper and its autostart entry.
    - rm /etc/xdg/autostart/org.gnome.SettingsDaemon.DiskUtilityNotify.desktop /usr/libexec/gsd-disk-utility-notify
