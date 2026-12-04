kind: meson
description: Static libdisplay-info 0.3 linked into niri

# niri's libdisplay-info-sys crate rejects 0.4, which freedesktop-sdk ships.
# A static build in its own prefix keeps 0.3 out of the image.

build-depends:
- dakota.bst:freedesktop-sdk.bst:public-stacks/buildsystem-meson.bst
- dakota.bst:gnome-build-meta.bst:core-deps/hwdata.bst

sources:
- kind: git_repo
  url: freedesktop:emersion/libdisplay-info.git
  track: 0.3.0
  ref: 47a5590e9c4eb35d67651b8c05a55f1a48259329

variables:
  prefix: /opt/niri-libdisplay-info
  meson-local: >-
    -Ddefault_library=static
