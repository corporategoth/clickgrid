#!/bin/sh
# Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

# Links this project into a WoW AddOns folder for play-testing.  usage: tools/link.sh <path to Interface/AddOns>
set -eu
addons=${1:?usage: tools/link.sh <path to Interface/AddOns>}
project=$(cd "$(dirname "$0")/.." && pwd)
target=$addons/ClickGrid
[ -d "$addons" ] || { echo "not a folder: $addons" >&2; exit 1; }
if [ -L "$target" ]; then
  if [ "$(readlink -f "$target")" = "$project" ]; then echo "already linked: $target"; exit 0; fi
  echo "refusing: $target links somewhere else" >&2; exit 1
fi
[ ! -e "$target" ] || { echo "refusing: $target already exists" >&2; exit 1; }
ln -s "$project" "$target"
echo "linked $target -> $project"
