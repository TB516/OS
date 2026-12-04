kind: manual
description: Require signed OS updates from the image repository

build-depends:
- dakota.bst:freedesktop-sdk.bst:public-stacks/runtime-gnu.bst

# Stage after containers-common so our container policy replaces its own.
runtime-depends:
- dakota.bst:freedesktop-sdk.bst:components/containers-common.bst

variables:
  strip-binaries: ''

config:
  install-commands:
  - |
    mkdir -p "%{install-root}/etc/containers/registries.d"

    # Other images, such as Bluefin or Dakota, stay unrestricted.
    cat > "%{install-root}/etc/containers/policy.json" <<'EOF'
    {
        "default": [
            {
                "type": "insecureAcceptAnything"
            }
        ],
        "transports": {
            "docker": {
                "%{image-repository}": [
                    {
                        "type": "sigstoreSigned",
                        "keyPath": "/etc/pki/containers/os-image.pub",
                        "signedIdentity": {
                            "type": "matchRepository"
                        }
                    }
                ]
            }
        }
    }
    EOF

    # Signatures for the OS image are stored next to it in GHCR. CI writes
    # them there, and installed systems read them from there.
    cat > "%{install-root}/etc/containers/registries.d/os-image.yaml" <<'EOF'
    docker:
      %{image-repository}:
        use-sigstore-attachments: true
    EOF

public:
  bst:
    # Replace containers-common's policy.
    overlap-whitelist:
    - /etc/containers/policy.json
