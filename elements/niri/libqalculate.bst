kind: autotools
description: libqalculate for the Noctalia launcher's calculator

build-depends:
- dakota.bst:freedesktop-sdk.bst:public-stacks/buildsystem-autotools.bst

depends:
- dakota.bst:freedesktop-sdk.bst:components/curl.bst
- dakota.bst:freedesktop-sdk.bst:components/gmp.bst
- dakota.bst:freedesktop-sdk.bst:components/icu.bst
- dakota.bst:freedesktop-sdk.bst:components/libxml2.bst
- dakota.bst:freedesktop-sdk.bst:components/mpfr.bst
- dakota.bst:freedesktop-sdk.bst:public-stacks/runtime-minimal.bst

sources:
- kind: tar
  url: github:Qalculate/libqalculate/releases/download/v5.13.2/libqalculate-5.13.2.tar.gz
  ref: 81af6c54018d5cbc9ce4df5a82c3ffb7b195193d72dcabb904f522b69936f3e6

variables:
  # Only the library is needed; skip the qalc command-line tool.
  conf-local: >-
    --disable-textport
    --without-readline
