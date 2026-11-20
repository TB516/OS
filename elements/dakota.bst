kind: junction

sources:
- kind: git_repo
  url: github:projectbluefin/dakota.git
  # renovate: datasource=custom.dakota-build depName=projectbluefin/dakota
  track: testing
  ref: 49796ed4adddfef859a53155353c5d300387cd90
- kind: patch
  path: patches/dakota/secure-boot-helper.patch
- kind: patch
  path: patches/dakota/initramfs-firmware.patch
- kind: patch
  path: patches/dakota/gtk4-layer-shell-introspection.patch

config:
  options:
    arch: '%{arch}'
    x86_64_v3: true
    gaming: false
    # Sign only upstream; consume the published signatures here.
    secure_boot_signing: false
  overrides:
    gnome-build-meta.bst:core/meta-gnome-core-apps.bst: core/apps.bst
    gnome-build-meta.bst:oci/integration/os-release.bst: core/os-release.bst
    # Share the published kernel/modules between the OS and its initramfs.
    gnome-build-meta.bst:gnomeos/initramfs/signed-modules.bst: core/dakota-boot.bst
    plugins/buildstream-plugins.bst: plugins/buildstream-plugins.bst
    plugins/buildstream-plugins-community.bst: plugins/buildstream-plugins-community.bst
