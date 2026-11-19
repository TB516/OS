kind: stack
description: Host development tools. Language toolchains and build tools come from mise

depends:
- core/flatpak-builder.bst
- dakota.bst:freedesktop-sdk.bst:components/git.bst

# Containers for projects that need another distro or exact reproducibility.
- dakota.bst:freedesktop-sdk.bst:components/podman.bst
- dakota.bst:freedesktop-sdk.bst:components/containers-common.bst
- core/docker-compose.bst
- dakota.bst:gnome-build-meta.bst:freedesktop-sdk-extra.bst:components/distrobox.bst

# C toolchain for building against the image's libraries.
- dakota.bst:freedesktop-sdk.bst:components/gcc.bst
- dakota.bst:freedesktop-sdk.bst:components/binutils.bst
- dakota.bst:freedesktop-sdk.bst:components/pkg-config.bst
