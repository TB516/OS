kind: meson
description: GObject introspection data for gtk4-layer-shell

# Dakota builds gtk4-layer-shell without introspection, and patching that
# element invalidates Ghostty's cache key (forcing a full Zig rebuild on CI).
# Build only the GIR files and typelibs here alongside Dakota's library.

build-depends:
- dakota.bst:freedesktop-sdk.bst:public-stacks/buildsystem-meson.bst
- dakota.bst:gnome-build-meta.bst:sdk/gobject-introspection.bst

depends:
- dakota.bst:bluefin/gtk4-layer-shell.bst
- dakota.bst:gnome-build-meta.bst:sdk/gtk.bst
- dakota.bst:freedesktop-sdk.bst:public-stacks/runtime-minimal.bst

sources:
- kind: tar
  url: github:wmww/gtk4-layer-shell/archive/refs/tags/v1.3.0.tar.gz
  ref: 1ebb01ab14e98afd1727f68f64981c37bd23305b1f131f5667c02b94cf593192

variables:
  meson-local: >-
    -Dexamples=false
    -Dintrospection=true
    -Dvapi=false

config:
  install-commands:
    (>):
    - |
      # Keep only the GIR files and typelibs so there is no overlap with
      # dakota.bst:bluefin/gtk4-layer-shell.bst.
      rm -rf "%{install-root}%{includedir}" \
             "%{install-root}%{libdir}"/lib*.so* \
             "%{install-root}%{libdir}/pkgconfig"
