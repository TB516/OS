kind: stack
description: Login screen, first-account setup and shared desktop resources

# GNOME 51's shell stack also includes Tour and Sushi. Sushi pulls in the
# native Papers GUI, so keep the session selection explicit here.
depends:
# GDM's greeter and GNOME Initial Setup run GNOME Shell under gnome-session,
# which also brings in Mutter and GNOME Settings Daemon. Keep them until GDM
# is replaced; the GNOME desktop session itself is hidden below.
- dakota.bst:gnome-build-meta.bst:core/gdm.bst
- dakota.bst:gnome-build-meta.bst:core/gnome-initial-setup.bst
- dakota.bst:gnome-build-meta.bst:core/gnome-session.bst
- dakota.bst:gnome-build-meta.bst:core/gnome-shell.bst

- dakota.bst:gnome-build-meta.bst:core/gvfs-daemon.bst
- dakota.bst:gnome-build-meta.bst:core/orca.bst
- dakota.bst:gnome-build-meta.bst:sdk/adwaita-icon-theme.bst
- dakota.bst:gnome-build-meta.bst:sdk/glib-networking.bst
- dakota.bst:gnome-build-meta.bst:sdk/gsettings-desktop-schemas.bst

public:
  bst:
    integration-commands:
    # Offer only niri on the login screen. Fails if gnome-session renames it.
    - rm /usr/share/wayland-sessions/gnome.desktop
