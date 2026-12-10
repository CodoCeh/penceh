#!/bin/sh
# PenCeh для macOS и Linux:
#   curl -fsSL https://raw.githubusercontent.com/CodoCeh/penceh/main/install.sh | sh
set -eu

BASE="${PENCEH_BASE_URL:-https://github.com/CodoCeh/penceh/releases/latest/download}"
BIN="$HOME/.local/bin/penceh"

case "$(uname -s)-$(uname -m)" in
  Darwin-arm64) OS=mac;   ASSET=penceh-macos-arm64.zip ;;
  Linux-x86_64) OS=linux; ASSET=penceh-linux-x64.tar.gz ;;
  *) echo "Поддерживаются macOS на Apple Silicon и Linux x64. Здесь: $(uname -s) $(uname -m)."; exit 1 ;;
esac

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "Скачиваю $ASSET…"
curl -fsSL --retry 3 "$BASE/$ASSET" -o "$TMP/$ASSET"
curl -fsSL --retry 3 "$BASE/SHA256SUMS.txt" -o "$TMP/SHA256SUMS.txt"
expected="$(awk -v f="$ASSET" '$2 == f { print $1 }' "$TMP/SHA256SUMS.txt")"
if command -v sha256sum >/dev/null 2>&1; then
  actual="$(sha256sum "$TMP/$ASSET" | awk '{ print $1 }')"
else
  actual="$(shasum -a 256 "$TMP/$ASSET" | awk '{ print $1 }')"
fi
[ -n "$expected" ] && [ "$expected" = "$actual" ] || { echo "Контрольная сумма не совпала, ничего не установлено."; exit 1; }

[ -x "$BIN" ] && "$BIN" stop >/dev/null 2>&1 || true
mkdir -p "$HOME/.local/bin"

if [ "$OS" = mac ]; then
  APP="$HOME/Applications/PenCeh.app"
  unzip -q "$TMP/$ASSET" -d "$TMP/unpacked"
  mkdir -p "$HOME/Applications"
  rm -rf "$APP"
  mv "$TMP/unpacked/PenCeh.app" "$APP"
  xattr -dr com.apple.quarantine "$APP" 2>/dev/null || true
  ln -sf "$APP/Contents/MacOS/penceh" "$BIN"
else
  tar xzf "$TMP/$ASSET" -C "$TMP"
  install -m 755 "$TMP/penceh" "$BIN"
fi

echo "Установлен $("$BIN" --version): $BIN"
case ":$PATH:" in
  *":$HOME/.local/bin:"*) ;;
  *) echo "Чтобы команда penceh находилась, добавьте в настройки оболочки: export PATH=\"\$HOME/.local/bin:\$PATH\"" ;;
esac
echo

# при «curl | sh» на месте клавиатуры труба, поэтому ввод берётся из /dev/tty
if { : < /dev/tty; } 2>/dev/null; then
  "$BIN" agents < /dev/tty || true
else
  echo "Подключить к агентам: penceh agents on all"
fi

if [ "$OS" = mac ]; then
  echo
  echo "Включите PenCeh в настройках macOS: «Универсальный доступ» и «Запись экрана и системного звука»."
  "$BIN" permissions grant || echo "Не получилось открыть запрос. Повторите: penceh permissions grant"
fi
