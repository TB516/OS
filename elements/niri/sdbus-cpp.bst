kind: cmake
description: sdbus-c++ D-Bus bindings for Noctalia

build-depends:
- dakota.bst:freedesktop-sdk.bst:public-stacks/buildsystem-cmake.bst

depends:
- dakota.bst:freedesktop-sdk.bst:components/systemd-libs.bst
- dakota.bst:freedesktop-sdk.bst:public-stacks/runtime-minimal.bst

sources:
- kind: git_repo
  url: github:Kistler-Group/sdbus-cpp.git
  track: v2.3.1
  ref: ca073434d2c03c2b619f7e23f285cebbf32c7e46

variables:
  cmake-local: >-
    -DSDBUSCPP_BUILD_CODEGEN=OFF
    -DSDBUSCPP_BUILD_TESTS=OFF
    -DSDBUSCPP_BUILD_EXAMPLES=OFF
    -DSDBUSCPP_BUILD_DOCS=OFF
