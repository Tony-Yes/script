#!/usr/bin/env bash
# 一键切换 Debian 11 (bullseye) 停服后的官方归档源 (archive.debian.org)
set -euo pipefail

FORCE="${1:-}"

if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
  echo "❌ 请使用 root 权限运行（例如：sudo bash $0）" >&2
  exit 1
fi

if [[ -r /etc/os-release ]]; then
  # shellcheck disable=SC1091
  . /etc/os-release
  if [[ "${ID:-}" != "debian" || "${VERSION_ID:-}" != "11" ]]; then
    if [[ "$FORCE" != "--force" ]]; then
      echo "⚠️ 当前系统为 ${PRETTY_NAME:-unknown}，不是 Debian 11 (bullseye)。"
      echo "   如确认仍要强制执行，请运行：bash $0 --force"
      exit 1
    fi
  fi
fi

TS="$(date +%Y%m%d_%H%M%S)"
if [[ -f /etc/apt/sources.list ]]; then
  cp -a /etc/apt/sources.list "/etc/apt/sources.list.bak.${TS}"
  echo "📦 已备份原配置：/etc/apt/sources.list.bak.${TS}"
fi

cat <<'EOF' > /etc/apt/sources.list
deb http://archive.debian.org/debian bullseye main contrib non-free
deb http://archive.debian.org/debian bullseye-updates main contrib non-free
deb http://archive.debian.org/debian-security bullseye-security main contrib non-free
EOF

# 清理 sources.list.d 中残留的失效官方 bullseye 源
if [[ -d /etc/apt/sources.list.d ]]; then
  shopt -s nullglob
  for f in /etc/apt/sources.list.d/*.list; do
    if grep -qE '^\s*deb(-src)?\s+https?://(deb|security|ftp\.[a-z]+)\.debian\.org/.*bullseye' "$f"; then
      cp -a "$f" "${f}.bak.${TS}"
      sed -i -E 's|^(\s*deb(-src)?\s+https?://(deb|security|ftp\.[a-z]+)\.debian\.org/.*bullseye)|# [archived-disabled] \1|g' "$f"
      echo "🧹 已注释失效旧源：$f（备份：${f}.bak.${TS}）"
    fi
  done
  shopt -u nullglob
fi

cat <<'EOF' > /etc/apt/apt.conf.d/99no-check-valid-until
Acquire::Check-Valid-Until "false";
EOF

echo "✅ 已写入 archive.debian.org 归档源并关闭 Valid-Until 过期校验"
echo "🔄 正在执行 apt-get update ..."
apt-get update
echo "🎉 完成！现在可以正常使用 apt install 了。"
