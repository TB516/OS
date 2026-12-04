kind: manual
description: pnpm package manager for offline BuildStream builds

sources:
- kind: tar
  url: github:pnpm/pnpm/releases/download/v12.21.0/pnpm-linux-x64.tar.gz
  base-dir: ''
  ref: 84c4773bcf4a217f4083cd7b2a91e4cee6103cf42426c1282ef37d308f55a410

build-depends:
- dakota.bst:freedesktop-sdk.bst:public-stacks/runtime-gnu.bst

depends:
- dakota.bst:freedesktop-sdk.bst:public-stacks/runtime-minimal.bst

variables:
  strip-binaries: ''

config:
  install-commands:
  - install -Dm755 pnpm "%{install-root}%{libexecdir}/pnpm/pnpm"
  - cp -a dist "%{install-root}%{libexecdir}/pnpm/dist"
  - install -d "%{install-root}%{bindir}"
  - ln -s "%{libexecdir}/pnpm/pnpm" "%{install-root}%{bindir}/pnpm"
