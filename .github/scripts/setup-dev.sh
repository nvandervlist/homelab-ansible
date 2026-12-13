#!/usr/bin/env bash

set -e

# Create virtual environment
if [[ -z "$VIRTUAL_ENV" ]]; then
  printf "⚠️ Direnv is not installed; please install direnv: " >&2
  printf "🔗 https://github.com/photomotionbv/template-py-functions/tree/main/docs#readme\n" >&2
  exit 1
fi

# Install pre-commit
# shellcheck source=.github/scripts/setup-pre-commit.sh
source .github/scripts/setup-pre-commit.sh

# Setup development environment with required dependencies
poetry install

pre-commit install
