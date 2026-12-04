#!/usr/bin/bash
set -eu

# The live environment is built from the OS image, so its os-release names
# the OS. Dakota's setup has already written the installer config by now,
# including the recipe's image references from the workflow's base_imgref.
. /usr/lib/os-release
image="$(<"${BASH_SOURCE[0]%/*}/base_imgref")"
config=/etc/bootc-installer

# Dakota provides the installer launcher; only its display name is local.
sed -i "s/^Name=Dakota Installer\$/Name=Install $NAME/; s/^Icon=dakota\$/Icon=drive-harddisk/" \
    /usr/share/applications/org.bootcinstaller.Installer.desktop

jq --arg name "$NAME" '.distro_name = $name | .welcome_title = "Install \($name)"' \
    "$config/recipe.json" > "$config/recipe.json.new"
mv "$config/recipe.json.new" "$config/recipe.json"

jq --arg name "$NAME" --arg image "$image" \
    '.default_image = $image | .images[] |= (.name = $name | .imgref = $image | .nvidia_imgref = $image)' \
    "$config/images.json" > "$config/images.json.new"
mv "$config/images.json.new" "$config/images.json"

# Dakota's setup configures GDM autologin, which this image lacks. Log the
# live user in through greetd instead; greetd does this once per boot.
cat >> /etc/greetd/config.toml <<'EOF'

[initial_session]
command = "niri-session"
user = "liveuser"
EOF

# Never block the live session on the first-boot account prompt.
mkdir -p /etc/systemd/system
ln -sf /dev/null /etc/systemd/system/systemd-homed-firstboot.service
