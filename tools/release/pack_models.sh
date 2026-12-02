#!/bin/bash
# Packs the tracking models for a release of github.com/koshizuow/models that CI downloads
# (.github/workflows/release.yml): exactly the files models/SHA256SUMS lists, at their paths, so CI can check them
# with it. The next set is yorishiro-tracking-v2 (v1 is up; a set there is never replaced).
#   MODELS_DIR=<models> tools/release/pack_models.sh <name>      (yorishiro-tracking-v2 -> yorishiro-tracking-v2.tar.gz)
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
NAME=${1:?usage: pack_models.sh <name>}
MODELS=$(realpath "${MODELS_DIR:-$ROOT/models}")
(cd "$MODELS" && sha256sum -c --quiet "$ROOT/models/SHA256SUMS") || { echo "the models do not match models/SHA256SUMS"; exit 1; }
tar czf "$NAME.tar.gz" -C "$MODELS" $(awk '{print $2}' "$ROOT/models/SHA256SUMS")
sha256sum "$NAME.tar.gz"
