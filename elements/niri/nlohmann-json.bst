kind: cmake
description: Header-only JSON library used to build Noctalia

build-depends:
- dakota.bst:freedesktop-sdk.bst:public-stacks/buildsystem-cmake.bst

sources:
- kind: git_repo
  url: github:nlohmann/json.git
  track: v3.12.0
  ref: 55f93686c01528224f448c19128836e7df245f72

variables:
  cmake-local: >-
    -DJSON_BuildTests=OFF
