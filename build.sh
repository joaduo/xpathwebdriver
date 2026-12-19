#!/bin/bash
set -euo pipefail

uv build
uvx twine check dist/*

echo
echo "Upload with: uv publish dist/*"
echo "(requires UV_PUBLISH_TOKEN or trusted publishing configured on PyPI)"
