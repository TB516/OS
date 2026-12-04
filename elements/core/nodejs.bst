kind: manual
description: Node.js runtime for Hydatos desktop components, kept off PATH

sources:
- kind: tar
  url: nodejs:v26.13.1/node-v26.13.1-linux-x64.tar.xz
  ref: 5c063e46bab0fbc1c17cc445d7ff129cbdcd0471be6ed83b6ab864f8143bc864

build-depends:
- dakota.bst:freedesktop-sdk.bst:public-stacks/runtime-gnu.bst

depends:
- dakota.bst:freedesktop-sdk.bst:public-stacks/runtime-minimal.bst

variables:
  strip-binaries: ''

config:
  install-commands:
  # Keep the runtime off PATH so host development toolchains still come from mise.
  - install -Dm755 bin/node "%{install-root}%{libexecdir}/hydatos/node"
  - install -Dm644 LICENSE "%{install-root}%{datadir}/licenses/hydatos-nodejs/LICENSE"
