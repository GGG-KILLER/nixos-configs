#! /usr/bin/env nix-shell
#! nix-shell -i bash -p nix-update nix git
# shellcheck shell=bash

set -euo pipefail

pushd "$(git rev-parse --show-toplevel)" > /dev/null
nix-update --flake moonlight-nightly --version=branch=main
popd > /dev/null
