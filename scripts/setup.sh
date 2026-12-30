#!/usr/bin/env bash
# Shared setup for Codespaces, Cursor cloud agents, the dev container, and CI.
# Installs the Node version pinned in .nvmrc when the current runtime differs,
# then installs locked Node packages and the existing Python development env.
# Does not read or write secrets.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

REQUIRED="$(tr -d '[:space:]' < "$ROOT/.nvmrc")"
if [[ -z "$REQUIRED" ]]; then
  echo "Missing Node pin in .nvmrc" >&2
  exit 1
fi

PREFIX="$HOME/.local/node-v${REQUIRED}"

node_version() {
  local bin="$1"
  if [[ -x "$bin" ]]; then
    "$bin" -v | sed 's/^v//'
  else
    echo ""
  fi
}

install_pinned_node() {
  local version="$1"
  local os arch tarball expected actual tmp
  os="$(uname -s)"
  arch="$(uname -m)"

  if [[ "$os" != "Linux" ]]; then
    echo "This setup script installs Node on Linux, including WSL2 and cloud containers. Found: $os" >&2
    exit 1
  fi

  case "$arch" in
    x86_64|amd64)
      arch="x64"
      expected="1866b4e5a0116e006cdffd40c32980429760613406df18fa5e8900efd0a662cd"
      ;;
    aarch64|arm64)
      arch="arm64"
      expected="445cbe20f8dd106dabd470c81bcb0f7758684dac81dc2b68dffcb8af6de927b5"
      ;;
    *)
      echo "Unsupported architecture: $arch" >&2
      exit 1
      ;;
  esac

  tarball="node-v${version}-linux-${arch}.tar.gz"
  tmp="$(mktemp -d)"

  echo "Installing Node.js ${version} (${arch})"
  curl -fsSL "https://nodejs.org/dist/v${version}/${tarball}" -o "$tmp/$tarball"
  actual="$(sha256sum "$tmp/$tarball" | awk '{print $1}')"
  if [[ "$actual" != "$expected" ]]; then
    rm -rf "$tmp"
    echo "Node.js tarball checksum mismatch for ${tarball}" >&2
    exit 1
  fi

  rm -rf "$PREFIX"
  mkdir -p "$PREFIX" "$HOME/.local/bin"
  tar -xzf "$tmp/$tarball" -C "$PREFIX" --strip-components=1
  rm -rf "$tmp"

  ln -sfn "$PREFIX/bin/node" "$HOME/.local/bin/node"
  ln -sfn "$PREFIX/bin/npm" "$HOME/.local/bin/npm"
  ln -sfn "$PREFIX/bin/npx" "$HOME/.local/bin/npx"

  if command -v sudo >/dev/null 2>&1 && sudo -n true >/dev/null 2>&1; then
    sudo mkdir -p /usr/local/bin
    sudo ln -sfn "$PREFIX/bin/node" /usr/local/bin/node
    sudo ln -sfn "$PREFIX/bin/npm" /usr/local/bin/npm
    sudo ln -sfn "$PREFIX/bin/npx" /usr/local/bin/npx
  elif [[ -w /usr/local/bin ]]; then
    ln -sfn "$PREFIX/bin/node" /usr/local/bin/node
    ln -sfn "$PREFIX/bin/npm" /usr/local/bin/npm
    ln -sfn "$PREFIX/bin/npx" /usr/local/bin/npx
  fi
}

if [[ "$(node_version "$PREFIX/bin/node")" != "$REQUIRED" ]]; then
  if command -v node >/dev/null 2>&1 && [[ "$(node -v | sed 's/^v//')" == "$REQUIRED" ]]; then
    echo "Using existing Node.js $(node -v)"
  else
    command -v curl >/dev/null 2>&1 || {
      echo "curl is required to install Node.js ${REQUIRED}" >&2
      exit 1
    }
    install_pinned_node "$REQUIRED"
  fi
fi

if [[ -x "$PREFIX/bin/node" ]]; then
  export PATH="$PREFIX/bin:$HOME/.local/bin:$PATH"
  hash -r
fi

CURRENT="$(node -v | sed 's/^v//')"
if [[ "$CURRENT" != "$REQUIRED" ]]; then
  echo "Node.js ${REQUIRED} is required. Found: ${CURRENT:-none}" >&2
  echo "Open a new shell, or put $PREFIX/bin on PATH." >&2
  exit 1
fi

if [[ -f "$ROOT/package-lock.json" ]]; then
  npm ci
fi

PYTHON_VERSION="$(tr -d '[:space:]' < "$ROOT/.python-version")"

python_minor() {
  local bin="$1"
  "$bin" -c 'import sys; print(f"{sys.version_info.major}.{sys.version_info.minor}")'
}

UV_VERSION="0.14.0"

install_uv() {
  echo "Installing uv ${UV_VERSION}"
  command -v curl >/dev/null 2>&1 || {
    echo "curl is required to install uv" >&2
    exit 1
  }
  curl --proto '=https' --tlsv1.2 -LsSf "https://astral.sh/uv/${UV_VERSION}/install.sh" | sh
  export PATH="${HOME}/.local/bin:/usr/local/bin:${PATH}"
  command -v uv >/dev/null 2>&1 || {
    echo "uv installation finished but uv is not on PATH" >&2
    exit 1
  }
}

install_python() {
  if ! command -v uv >/dev/null 2>&1; then
    install_uv
  fi
  echo "Installing Python ${PYTHON_VERSION}"
  uv python install "${PYTHON_VERSION}"
}

PYTHON_BIN=""
if command -v "python${PYTHON_VERSION}" >/dev/null 2>&1; then
  PYTHON_BIN="$(command -v "python${PYTHON_VERSION}")"
elif command -v python3 >/dev/null 2>&1 && [[ "$(python_minor python3)" == "$PYTHON_VERSION" ]]; then
  PYTHON_BIN="$(command -v python3)"
else
  install_python
  PYTHON_BIN="$(uv python find "${PYTHON_VERSION}")"
fi

if [[ -z "$PYTHON_BIN" ]]; then
  echo "Python ${PYTHON_VERSION} is required. Found: none" >&2
  exit 1
fi

FOUND_PYTHON="$(python_minor "$PYTHON_BIN")"
if [[ "$FOUND_PYTHON" != "$PYTHON_VERSION" ]]; then
  echo "Python ${PYTHON_VERSION} is required. Found: ${FOUND_PYTHON} from ${PYTHON_BIN}" >&2
  exit 1
fi

install_python_build_deps() {
  if command -v krb5-config >/dev/null 2>&1; then
    return
  fi
  if command -v apt-get >/dev/null 2>&1 && command -v sudo >/dev/null 2>&1 && sudo -n true >/dev/null 2>&1; then
    echo "Installing Kerberos development libraries required by arcgis"
    sudo apt-get update
    sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      libkrb5-dev
    command -v krb5-config >/dev/null 2>&1 || {
      echo "libkrb5-dev installation did not provide krb5-config" >&2
      exit 1
    }
    return
  fi
  echo "krb5-config is required to install the pinned arcgis dependency" >&2
  exit 1
}

install_python_build_deps

if [[ ! -x "$ROOT/.venv/bin/python" ]]; then
  "$PYTHON_BIN" -m venv "$ROOT/.venv"
fi

"$ROOT/.venv/bin/python" -m pip install --upgrade pip
"$ROOT/.venv/bin/python" -m pip install -r "$ROOT/requirements-dev.txt"

echo "Setup complete. Node.js $(node -v) ($(command -v node)); Python $("$ROOT/.venv/bin/python" -V)"
