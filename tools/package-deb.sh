#!/usr/bin/env bash
set -euo pipefail
umask 022
[[ $# == 3 ]] || { echo 'Usage: package-deb.sh RELEASE_DIRECTORY OUTPUT_DIRECTORY VERSION' >&2; exit 2; }
release=$(realpath "$1")
output=$2 version=$3
upstream=$(jq -er '.version' "$release/release.json")
[[ $upstream =~ ^[0-9]+\.[0-9]+\.[0-9]+(-dev\.[0-9]+)?$ ]]
# The ~upgradetest suffix is used only for the lower-version CI fixture.
[[ $version == "${upstream/-dev./~dev.}-1" || $version == "${upstream/-dev./~dev.}-1~upgradetest" ]]
(cd "$release" && sha256sum --check --strict SHA256SUMS)
export SOURCE_DATE_EPOCH
SOURCE_DATE_EPOCH=$(jq -er '.source_date_epoch' "$release/release.json")
[[ $SOURCE_DATE_EPOCH =~ ^[0-9]+$ ]]

stage=$(mktemp -d)
trap 'rm -rf -- "$stage"' EXIT
root=$stage/root
install -d "$root/DEBIAN" "$root/usr/bin" "$root/usr/lib" "$root/usr/share/doc/workspace-provisioner"
tar -xzf "$release/workspace-provisioner.tar.gz" -C "$root/usr/lib" --no-same-owner
app=$root/usr/lib/workspace-provisioner
cmp "$app/release.json" "$release/release.json"
test -f "$app/vendor/autoload.php"
test -x "$app/bin/workspace"
install -m 0644 "$app/LICENSE" "$root/usr/share/doc/workspace-provisioner/copyright"
cat > "$root/usr/bin/workspace" <<'LAUNCHER'
#!/bin/sh
exec /usr/bin/php8.3 /usr/lib/workspace-provisioner/bin/workspace "$@"
LAUNCHER
chmod 0755 "$root/usr/bin/workspace"
cat > "$root/DEBIAN/control" <<CONTROL
Package: workspace-provisioner
Version: $version
Architecture: amd64
Section: admin
Priority: optional
Maintainer: JoomEngine contributors <joomengine@users.noreply.github.com>
Depends: php8.3-cli, php8.3-common, incus-client, skopeo
Suggests: php8.3-pgsql
Homepage: https://github.com/joomengine/workspace-provisioner
Description: JoomEngine workspace provisioning CLI
 Provision isolated Incus workspaces for Joomla Component Builder development.
CONTROL
find "$root" -exec touch -h -d "@$SOURCE_DATE_EPOCH" {} +
mkdir -p "$output"
dpkg-deb --root-owner-group --build "$root" "$output/workspace-provisioner_${version}_amd64.deb"
