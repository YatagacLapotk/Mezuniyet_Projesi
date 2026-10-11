#!/bin/bash
# Build and run I_CACHE_TB with Verilator inside Docker (for hosts where
# Verilator does not run natively, e.g. macOS).
#
# The project root is mounted at the SAME absolute path inside the container,
# because I_CACHE.v and I_CACHE_TB.sv `include sabit_veriler.vh by absolute path.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../../.." && pwd)"
IMAGE="${VERILATOR_IMAGE:-verilator/verilator:latest}"

docker run --rm \
    -v "$ROOT:$ROOT" \
    -w "$HERE" \
    --entrypoint bash \
    "$IMAGE" -c "
        set -e
        verilator --binary --timing --trace -Wno-fatal -Wno-lint -Wno-style \
            --top-module I_CACHE_tb \
            -Mdir obj_dir \
            '$ROOT/CPU/CACHE/I_CACHE.v' \
            '$HERE/I_CACHE_TB.sv'
        ./obj_dir/VI_CACHE_tb
    "
