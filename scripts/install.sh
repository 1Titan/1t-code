#!/usr/bin/env sh
# 1t-code 安装脚本（macOS / Linux）
# 用法：
#   curl -fsSL <release-url>/install.sh | sh
#   或：ONE_T_VERSION=v0.3.0 sh scripts/install.sh
# 环境变量：
#   ONE_T_RELEASE_BASE  发布包下载基址（默认 https://github.com/1Titan/1t-code/releases/download）
#   ONE_T_VERSION       版本 tag（默认 latest 对应的 v0.3.0；如需固定请显式设置）
#   ONE_T_INSTALL_DIR   安装目录（默认 ~/.local/bin）
set -eu

VERSION="${ONE_T_VERSION:-v0.3.0}"
BASE="${ONE_T_RELEASE_BASE:-https://github.com/1Titan/1t-code/releases/download}"
INSTALL_DIR="${ONE_T_INSTALL_DIR:-$HOME/.local/bin}"

os="$(uname -s | tr '[:upper:]' '[:lower:]')"
arch="$(uname -m)"
case "$os" in
  linux) platform="linux" ;;
  darwin) platform="macos" ;;
  *) echo "不支持的系统：$os（请使用 Windows 的 install.ps1 或从源码构建）" >&2; exit 1 ;;
esac
case "$arch" in
  x86_64|amd64) cpu="x64" ;;
  arm64|aarch64) cpu="arm64" ;;
  *) echo "不支持的架构：$arch" >&2; exit 1 ;;
esac

asset="1t-${platform}-${cpu}"
url="${BASE}/${VERSION}/${asset}"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

echo "下载 $url ..."
if command -v curl >/dev/null 2>&1; then
  curl -fL "$url" -o "$tmp/1t"
  curl -fL "${url}.sha256" -o "$tmp/1t.sha256" || true
elif command -v wget >/dev/null 2>&1; then
  wget -O "$tmp/1t" "$url"
  wget -O "$tmp/1t.sha256" "${url}.sha256" || true
else
  echo "需要 curl 或 wget" >&2; exit 1
fi

# 如果发布了 .sha256 文件则校验
if [ -s "$tmp/1t.sha256" ]; then
  expected="$(awk '{print $1}' "$tmp/1t.sha256")"
  if command -v sha256sum >/dev/null 2>&1; then
    actual="$(sha256sum "$tmp/1t" | awk '{print $1}')"
  else
    actual="$(shasum -a 256 "$tmp/1t" | awk '{print $1}')"
  fi
  if [ "$expected" != "$actual" ]; then
    echo "校验失败：期望 $expected，实际 $actual" >&2; exit 1
  fi
  echo "SHA-256 校验通过"
else
  echo "提示：未找到 .sha256 校验文件，跳过校验" >&2
fi

mkdir -p "$INSTALL_DIR"
install -m 755 "$tmp/1t" "$INSTALL_DIR/1t"
echo "已安装到 $INSTALL_DIR/1t"
case ":$PATH:" in
  *":$INSTALL_DIR:"*) ;;
  *)
    for rc in "$HOME/.bashrc" "$HOME/.zshrc" "$HOME/.profile"; do
      [ -e "$rc" ] || continue
      if ! grep -q '.local/bin' "$rc" 2>/dev/null; then
        printf '\nexport PATH="$HOME/.local/bin:$PATH"\n' >> "$rc"
        echo "已把 ~/.local/bin 写入 $rc（新开终端生效）"
      fi
    done
    ;;
esac
"$INSTALL_DIR/1t" --version || true
echo "配置 API Key 后运行 1t 启动 TUI；运行 1t doctor 自检。"
