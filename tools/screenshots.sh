#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 LSyaRE
#
# Makes the README's screenshots in docs/screenshots/, from a throwaway data and config folder
# (some recommended presets already there, so the one-time question and the Recommended screen
# show both "Added" and "Add"). Your own presets and settings are not touched.
# Usage: tools/screenshots.sh   (from the repo root, after building ./presetray; needs a desktop session)
set -eu
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/data/easyeffects/output" "$tmp/data/easyeffects/input" "$tmp/config" docs/screenshots
for p in Neutral "Bass Boost" "Gentle V" Warm "Movie Night" Gaming "Laptop Speakers"; do
	cp "presets/output/$p.json" "$tmp/data/easyeffects/output/"
done
cp presets/input/*.json "$tmp/data/easyeffects/input/"
XDG_DATA_HOME="$tmp/data" XDG_CONFIG_HOME="$tmp/config" ./presetray --screenshots "$PWD/docs/screenshots"
ls docs/screenshots
