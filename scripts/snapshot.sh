#!/usr/bin/env bash
# Renders the cat in each mood to docs/images/cat-*.png.
set -euo pipefail
cd "$(dirname "$0")/.."
swift run OrcaPet --snapshot docs/images
