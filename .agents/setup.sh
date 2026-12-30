#!/usr/bin/env bash
set -euo pipefail

GODOT_VERSION="4.8-stable"
GODOT_ZIP="Godot_v${GODOT_VERSION}_linux.x86_64.zip"
GODOT_BIN_NAME="Godot_v${GODOT_VERSION}_linux.x86_64"
GODOT_URL="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/${GODOT_ZIP}"
GODOT_SHA512="3b56f9fe8f0ea24c9af9ed820d6f7897664aef4aa0fba5fa8cfc2ed6022782bba1a7a1ca69b940e680b0e942b3e154c651db1609c9eb9c96f31f2fad8352193b"
GODOT_DIR="${HOME}/.local/opt/godot-${GODOT_VERSION}"
GODOT_BIN="${GODOT_DIR}/${GODOT_BIN_NAME}"

# Ensure ~/.bashrc works in non-interactive shells and includes ~/.local/bin
touch "${HOME}/.bashrc"
sed -i '/case \$- in/,/esac/d' "${HOME}/.bashrc" 2>/dev/null || true
mkdir -p "${HOME}/.local/bin"
grep -qxF 'export PATH="$HOME/.local/bin:$PATH"' "${HOME}/.bashrc" || \
  echo 'export PATH="$HOME/.local/bin:$PATH"' >> "${HOME}/.bashrc"
export PATH="${HOME}/.local/bin:${PATH}"

# 1. Install Godot 4.8-stable (Standard, GDScript, Linux x86_64)
if [ "$(uname -s)" = "Linux" ] && [ "$(uname -m)" = "x86_64" ]; then
  if [ ! -x "${GODOT_BIN}" ]; then
    tmp_dir="$(mktemp -d)"
    trap 'rm -rf "${tmp_dir}"' EXIT
    curl -fsSL -o "${tmp_dir}/${GODOT_ZIP}" "${GODOT_URL}"
    echo "${GODOT_SHA512}  ${tmp_dir}/${GODOT_ZIP}" | sha512sum -c -
    mkdir -p "${GODOT_DIR}"
    unzip -oq "${tmp_dir}/${GODOT_ZIP}" -d "${GODOT_DIR}"
    chmod +x "${GODOT_BIN}"
    rm -rf "${tmp_dir}"
    trap - EXIT
  fi
  ln -sfn "${GODOT_BIN}" "${HOME}/.local/bin/godot"
  ln -sfn "${GODOT_BIN}" "${HOME}/.local/bin/godot4"
  if command -v sudo >/dev/null 2>&1 && sudo -n true 2>/dev/null; then
    sudo ln -sfn "${GODOT_BIN}" /usr/local/bin/godot
    sudo ln -sfn "${GODOT_BIN}" /usr/local/bin/godot4
  fi
fi

# 2. Install Mesa Vulkan software driver (Lavapipe) for cloud Xvfb rendering alongside GL Compatibility
if command -v apt-get >/dev/null 2>&1 && ! dpkg -s mesa-vulkan-drivers >/dev/null 2>&1; then
  if command -v sudo >/dev/null 2>&1 && sudo -n true 2>/dev/null; then
    sudo apt-get update -qq
    sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends mesa-vulkan-drivers
  fi
fi

# 3. Install Python 3D/GLB asset pipeline & GDScript lint/format tools
if ! python3 -c "import PIL, numpy, trimesh, pygltflib, scipy" >/dev/null 2>&1 \
   || ! command -v gdlint >/dev/null 2>&1 \
   || ! command -v gdformat >/dev/null 2>&1; then
  PY_BIN="$(python3 -c 'import sys; print(sys.executable)')"
  if command -v uv >/dev/null 2>&1; then
    uv pip install --python "${PY_BIN}" --quiet numpy trimesh pygltflib scipy gdtoolkit
  else
    "${PY_BIN}" -m pip install --quiet numpy trimesh pygltflib scipy gdtoolkit
  fi
  if command -v pyenv >/dev/null 2>&1; then
    pyenv rehash
  fi
fi
