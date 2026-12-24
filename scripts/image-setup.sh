#!/bin/bash
# Adds Git LFS to a golden image. Runs in the build VM as `cryo`:
#   cryo image build --xcode --run scripts/image-setup.sh --tag <name>
# Without it, xcodebuild can't resolve Swift packages that use LFS ("Git LFS is not installed").
set -euo pipefail

version=3.8.1
sha256=0ba10e897e0496412cd86eacaed4ed554c97ddc29bc5c709d28faa5eaaa2222c # from the release's sha256sums.asc

dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT

curl -fsSL --retry 3 -o "$dir/git-lfs.zip" \
	"https://github.com/git-lfs/git-lfs/releases/download/v$version/git-lfs-darwin-arm64-v$version.zip"
echo "$sha256  $dir/git-lfs.zip" | shasum -a 256 -c -
unzip -q "$dir/git-lfs.zip" -d "$dir"

sudo mkdir -p /usr/local/bin
sudo install -m 755 "$dir/git-lfs-$version/git-lfs" /usr/local/bin/git-lfs
# `ssh <capsule> <command>` has no /usr/local/bin on PATH, but git always searches its own exec path.
sudo ln -sf /usr/local/bin/git-lfs "$(git --exec-path)/git-lfs"

git lfs install --skip-repo
env PATH=/usr/bin:/bin:/usr/sbin:/sbin git lfs version
