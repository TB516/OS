kind: cmake
description: md4c Markdown parser for Noctalia's notifications

build-depends:
- dakota.bst:freedesktop-sdk.bst:public-stacks/buildsystem-cmake.bst

depends:
- dakota.bst:freedesktop-sdk.bst:public-stacks/runtime-minimal.bst

sources:
- kind: git_repo
  url: github:mity/md4c.git
  track: v0.6.0
  ref: 7fc1815a5eeba2af7d6120a76202bf59f3b6e6e4
