# Install Workspace Provisioner using APT

The [JoomEngine package page](https://get.vastdevelopmentmethod.com/assets/install.html?owner=joomengine)
lists available builds. The first target is Ubuntu 24.04 (amd64). The
`workspace-provisioner` package installs the `workspace` command, PHP runtime
files, and Composer autoloader. APT resolves PHP 8.3 and the Incus client from
Ubuntu. Managed Incus hosts and private operator configuration are set up
according to the [operator guide](operations.md).

Before adding the feed, compare the downloaded key's primary fingerprint with the
reviewed fingerprint published in the GitHub release notes. The first live
publication and Incus workspace upgrade remain to be qualified.
[GitHub releases](https://github.com/joomengine/workspace-provisioner/releases)

```sh
feed=https://get.vastdevelopmentmethod.com/api/packages/joomengine/debian
curl --fail --silent --show-error "$feed/repository.key" -o vdm-joomengine-debian.asc
gpg --show-keys --with-fingerprint vdm-joomengine-debian.asc
```

After confirming the fingerprint, register the Ubuntu feed:

```sh
sudo install -d -m 0755 /etc/apt/keyrings
sudo install -m 0644 vdm-joomengine-debian.asc /etc/apt/keyrings/vdm-joomengine.asc
sudo tee /etc/apt/sources.list.d/vdm-joomengine-noble.sources >/dev/null <<EOF_APT
Types: deb
URIs: $feed
Suites: noble
Components: main
Architectures: amd64
Signed-By: /etc/apt/keyrings/vdm-joomengine.asc
EOF_APT
sudo apt update
apt-cache policy workspace-provisioner
sudo apt install workspace-provisioner
workspace help
```

Upgrade with `sudo apt update && sudo apt install --only-upgrade workspace-provisioner`.
Remove with `sudo apt remove workspace-provisioner`. Keep private operator
configuration and state in their external directories.

## Release configuration

Set the HTTPS origin in `VDM_PACKAGES_URL`, the registry username in
`VDM_PACKAGES_USE` and the package-write token in `VDM_PACKAGES_TOKE`. Protect the
`vdm-packages` environment for the reviewed `main` branch. Record the reviewed
Debian registry key in `VDM_PACKAGES_DEB_FINGERPRINT` and in the GitHub release notes.
The VDM job runs after the stable archive release and the Ubuntu package tests.
