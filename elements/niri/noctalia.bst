kind: meson
description: Noctalia desktop shell

build-depends:
- dakota.bst:freedesktop-sdk.bst:public-stacks/buildsystem-meson.bst
- dakota.bst:freedesktop-sdk.bst:components/wayland-protocols.bst
- niri/nlohmann-json.bst
- niri/stb.bst

depends:
- niri/libqalculate.bst
- niri/libsodium.bst
- niri/md4c.bst
- niri/sdbus-cpp.bst
- dakota.bst:freedesktop-sdk.bst:components/cairo.bst
- dakota.bst:freedesktop-sdk.bst:components/curl.bst
- dakota.bst:freedesktop-sdk.bst:components/fontconfig.bst
- dakota.bst:freedesktop-sdk.bst:components/freetype.bst
- dakota.bst:freedesktop-sdk.bst:components/glib.bst
- dakota.bst:freedesktop-sdk.bst:components/harfbuzz.bst
- dakota.bst:freedesktop-sdk.bst:components/libepoxy.bst
- dakota.bst:freedesktop-sdk.bst:components/libglvnd.bst
- dakota.bst:freedesktop-sdk.bst:components/libical.bst
- dakota.bst:freedesktop-sdk.bst:components/libjxl.bst
- dakota.bst:freedesktop-sdk.bst:components/librsvg.bst
- dakota.bst:freedesktop-sdk.bst:components/libsecret.bst
- dakota.bst:freedesktop-sdk.bst:components/libwebp.bst
- dakota.bst:freedesktop-sdk.bst:components/libxkbcommon.bst
- dakota.bst:freedesktop-sdk.bst:components/libxml2.bst
- dakota.bst:freedesktop-sdk.bst:components/linux-pam.bst
- dakota.bst:freedesktop-sdk.bst:components/pango.bst
- dakota.bst:freedesktop-sdk.bst:components/pipewire.bst
- dakota.bst:freedesktop-sdk.bst:components/polkit.bst
- dakota.bst:freedesktop-sdk.bst:components/sndfile.bst
- dakota.bst:freedesktop-sdk.bst:components/tomlplusplus.bst
- dakota.bst:freedesktop-sdk.bst:components/wayland.bst
- dakota.bst:freedesktop-sdk.bst:components/wireplumber.bst
- dakota.bst:freedesktop-sdk.bst:public-stacks/runtime-minimal.bst

sources:
- kind: git_repo
  url: github:noctalia-dev/noctalia.git
  track: v5.5.0
  ref: c2573248a89470383e41b8e1ac432424691cbc1f

variables:
  # Noctalia's release build drops its debug label and development assertions.
  meson-global: --buildtype=release --wrap-mode=nodownload
  # jemalloc is optional and not in freedesktop-sdk; glibc's allocator is used.
  meson-local: >-
    -Djemalloc=disabled
    -Dtests=disabled

config:
  install-commands:
    (>):
    # Noctalia ships this unit as a template under its assets; make it a user unit.
    - install -Dm644 '%{install-root}%{datadir}/noctalia/assets/noctalia.service' -t '%{install-root}%{prefix}/lib/systemd/user'
    # The service already runs the shell, so make the launcher entry open
    # Settings, and keep it out of GNOME, where it would start a second shell.
    - |
      entry='%{install-root}%{datadir}/applications/dev.noctalia.Noctalia.desktop'
      sed -i -e 's/^Exec=noctalia --daemon$/Exec=noctalia msg settings-open/' \
        -e 's/^Type=Application$/&\nNotShowIn=GNOME;/' "$entry"
      grep -qx 'Exec=noctalia msg settings-open' "$entry"
      grep -qx 'NotShowIn=GNOME;' "$entry"
