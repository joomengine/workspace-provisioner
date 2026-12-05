#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
[[ $# == 3 ]]
release=$1 output=$2 version=$3
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
older="$version~upgradetest"
dpkg --compare-versions "$older" lt "$version"
bash "$root/tools/package-deb.sh" "$release" "$work" "$older"
bash "$root/tools/package-deb.sh" "$release" "$output" "$version"

# Hosted Ubuntu runner only. Both builds are installed through APT, including
# dependency resolution. The lower version rehearses an upgrade before a feed exists.
export DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=l
sudo apt-get update -qq
chmod 0755 "$work"
previous="$work/workspace-provisioner_${older}_amd64.deb"
candidate="$work/workspace-provisioner_${version}_amd64.deb"
install -m 0644 "$output/workspace-provisioner_${version}_amd64.deb" "$candidate"
sudo apt-get install -y --no-install-recommends "$previous"
cd "$work"
workspace help
install -d -m 0700 "$work/incus"
install -m 0600 "$root/examples/inventory.lab.json" "$work/inventory.json"
cat > "$work/catalog.json" <<'CATALOG'
{
  "standard": {
    "vm_image": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa",
    "jcb_image": "docker.io/example/jcb:stable",
    "database_image": "docker.io/example/database:stable",
    "development_image": "docker.io/example/development:stable",
    "uid": 1000,
    "gid": 1000
  }
}
CATALOG
chmod 0600 "$work/catalog.json"
workspace configure --directory "$work/operator" --inventory "$work/inventory.json" \
    --catalog "$work/catalog.json" --incus-config "$work/incus"
workspace validate --config "$work/operator/operator.json"
workspace state:migrate --config "$work/operator/operator.json"
find "$work/operator" -type f -print0 | sort -z | xargs -0 sha256sum > "$work/private.sha256"

sudo apt-get install -y --no-install-recommends "$candidate"
test "$(dpkg-query -W -f='${Version}' workspace-provisioner)" = "$version"
workspace validate --config "$work/operator/operator.json"
sha256sum --check "$work/private.sha256"
incus --version
sudo apt-get remove -y workspace-provisioner
sha256sum --check "$work/private.sha256"
