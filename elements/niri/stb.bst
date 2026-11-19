kind: manual
description: stb single-file image headers used to build Noctalia

build-depends:
- dakota.bst:freedesktop-sdk.bst:public-stacks/buildsystem-make.bst

sources:
- kind: git_repo
  url: github:nothings/stb.git
  track: master
  ref: 73c888aef0bee92c5ff20f8e4ebf4df93119a4ea

config:
  install-commands:
  # stb_image_resize2.h now lives under deprecated/; Noctalia still expects it.
  - install -Dm644 stb_image_write.h deprecated/stb_image_resize2.h -t '%{install-root}%{includedir}/stb'
