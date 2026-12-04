kind: stack
description: Flatpak Builder and the host tools it calls while building apps

depends:
- dakota.bst:freedesktop-sdk.bst:components/flatpak-builder.bst
- dakota.bst:freedesktop-sdk.bst:components/appstream.bst
- dakota.bst:freedesktop-sdk.bst:components/desktop-file-utils.bst
- dakota.bst:freedesktop-sdk.bst:components/elfutils.bst
- dakota.bst:freedesktop-sdk.bst:components/binutils.bst
- dakota.bst:freedesktop-sdk.bst:components/patch.bst
