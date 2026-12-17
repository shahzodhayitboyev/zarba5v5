#!/usr/bin/env bash
# ZARBA 5v5 — Linux installer yig'uvchi.
# Ishlatish: installer/linux/build.sh <zarba5v5.x86_64> <versiya> [chiqish_papkasi]
# Natija:
#   <chiqish>/zarba5v5-<versiya>-linux-x86_64.run   (hamma distrolar uchun o'z-o'zidan ochiladigan installer)
#   <chiqish>/zarba5v5_<versiya>_amd64.deb          (Debian / Ubuntu / Mint uchun)
set -euo pipefail

BIN="${1:?Ishlatish: $0 <binar fayl> <versiya> [chiqish papkasi]}"
VER="${2:?versiya kerak (masalan 1.0.0)}"
OUT="${3:-dist}"

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
APP_ID="zarba5v5"
APP_NAME="ZARBA 5v5"
COMMENT="5 ga 5 taktik otishma — botlar, 1 ga 1 va hotspot/Wi-Fi multiplayer"

[ -f "$BIN" ] || { echo "Binar fayl topilmadi: $BIN" >&2; exit 1; }
[ -f "$ROOT/icon.png" ] || { echo "icon.png topilmadi" >&2; exit 1; }
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
BIN="$(cd "$(dirname "$BIN")" && pwd)/$(basename "$BIN")"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# ---------- Ikonkalar ----------
make_icons() {  # $1 = icons/hicolor ildizi
  local base="$1" s
  for s in 512 256 128 64 48; do
    mkdir -p "$base/${s}x${s}/apps"
    if [ "$s" = 512 ]; then
      install -m 0644 "$ROOT/icon.png" "$base/512x512/apps/$APP_ID.png"
    elif command -v convert >/dev/null 2>&1; then
      convert "$ROOT/icon.png" -resize "${s}x${s}" "$base/${s}x${s}/apps/$APP_ID.png"
    elif command -v python3 >/dev/null 2>&1; then
      python3 -I - "$ROOT/icon.png" "$base/${s}x${s}/apps/$APP_ID.png" "$s" <<'PY'
import sys
from PIL import Image
Image.open(sys.argv[1]).resize((int(sys.argv[3]),) * 2, Image.LANCZOS).save(sys.argv[2])
PY
    else
      rmdir "$base/${s}x${s}/apps" "$base/${s}x${s}"
    fi
  done
}

desktop_file() {  # $1 = Exec yo'li
  cat <<EOF
[Desktop Entry]
Type=Application
Version=1.0
Name=$APP_NAME
GenericName=Taktik otishma
Comment=$COMMENT
Exec="$1"
Icon=$APP_ID
Terminal=false
Categories=Game;ActionGame;
Keywords=zarba;shooter;fps;5v5;otishma;
StartupNotify=true
EOF
}

# =====================================================================
# 1) .run — o'z-o'zidan ochiladigan installer
# =====================================================================
PAY="$WORK/payload"
mkdir -p "$PAY"
install -m 0755 "$BIN" "$PAY/$APP_ID"
make_icons "$PAY/icons"
tar -C "$PAY" -czf "$WORK/payload.tar.gz" .
SHA="$(sha256sum "$WORK/payload.tar.gz" | cut -d' ' -f1)"

RUN="$OUT/zarba5v5-$VER-linux-x86_64.run"
cat > "$RUN" <<'HEADER'
#!/bin/sh
# ZARBA 5v5 — Linux installer
APP_ID="zarba5v5"
APP_NAME="ZARBA 5v5"
VERSION="@VERSION@"
PAYLOAD_SHA256="@SHA256@"
COMMENT="@COMMENT@"

usage() {
  cat <<EOF
$APP_NAME $VERSION — Linux installer

Ishlatish: sh $(basename "$0") [variant]

  (variantsiz)     root bo'lsa tizimga (/opt), aks holda faqat sizga (~/.local) o'rnatadi
  --user           faqat joriy foydalanuvchiga o'rnatish (~/.local)
  --system         hamma foydalanuvchilarga o'rnatish (/opt, sudo kerak)
  --uninstall      o'chirish (o'rnatilgan joyni o'zi topadi)
  --help           shu yordam
EOF
}

MODE=""
ACTION="install"
for a in "$@"; do
  case "$a" in
    --user) MODE=user ;;
    --system) MODE=system ;;
    --uninstall) ACTION=uninstall ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Noma'lum parametr: $a" >&2; usage >&2; exit 2 ;;
  esac
done
[ -n "$MODE" ] || { [ "$(id -u)" = 0 ] && MODE=system || MODE=user; }

if [ "$MODE" = system ]; then
  if [ "$(id -u)" != 0 ]; then
    echo "Tizimga o'rnatish uchun root kerak:  sudo sh $0 --system" >&2
    exit 1
  fi
  APP_DIR="/opt/$APP_ID"
  BIN_LINK="/usr/local/bin/$APP_ID"
  DESKTOP_DIR="/usr/share/applications"
  ICON_DIR="/usr/share/icons/hicolor"
else
  DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
  APP_DIR="$DATA/$APP_ID"
  BIN_LINK="$HOME/.local/bin/$APP_ID"
  DESKTOP_DIR="$DATA/applications"
  ICON_DIR="$DATA/icons/hicolor"
fi

refresh_caches() {
  command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$DESKTOP_DIR" >/dev/null 2>&1 || true
  command -v gtk-update-icon-cache >/dev/null 2>&1 && gtk-update-icon-cache -q -t -f "$ICON_DIR" >/dev/null 2>&1 || true
}

do_uninstall() {
  echo "$APP_NAME o'chirilmoqda ($MODE)..."
  rm -f "$BIN_LINK" "$DESKTOP_DIR/$APP_ID.desktop"
  for s in 512 256 128 64 48; do rm -f "$ICON_DIR/${s}x${s}/apps/$APP_ID.png"; done
  rm -rf "$APP_DIR"
  refresh_caches
  echo "Tayyor. (O'yin sozlamalari/saqlashlari ~/.local/share/godot/app_userdata/ da qoladi.)"
}

if [ "$ACTION" = uninstall ]; then
  do_uninstall
  exit 0
fi

# ---- o'rnatish ----
ARCHIVE_LINE=$(awk '/^__ARCHIVE_BELOW__$/ { print NR + 1; exit }' "$0")
[ -n "$ARCHIVE_LINE" ] || { echo "Installer buzilgan (arxiv topilmadi)." >&2; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT INT TERM

echo "== $APP_NAME $VERSION o'rnatilmoqda ($MODE) =="
tail -n +"$ARCHIVE_LINE" "$0" > "$TMP/payload.tar.gz"
if command -v sha256sum >/dev/null 2>&1; then
  GOT="$(sha256sum "$TMP/payload.tar.gz" | cut -d' ' -f1)"
  [ "$GOT" = "$PAYLOAD_SHA256" ] || { echo "Xato: installer fayli shikastlangan (SHA-256 mos emas)." >&2; exit 1; }
fi
mkdir "$TMP/x"
tar -xzf "$TMP/payload.tar.gz" -C "$TMP/x"

# Eski versiyani tozalab, yangisini qo'yamiz
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR" "$(dirname "$BIN_LINK")" "$DESKTOP_DIR"
install -m 0755 "$TMP/x/$APP_ID" "$APP_DIR/$APP_ID"
ln -sf "$APP_DIR/$APP_ID" "$BIN_LINK"

for d in "$TMP"/x/icons/*x*; do
  s="$(basename "$d")"
  mkdir -p "$ICON_DIR/$s/apps"
  install -m 0644 "$d/apps/$APP_ID.png" "$ICON_DIR/$s/apps/$APP_ID.png"
done

cat > "$DESKTOP_DIR/$APP_ID.desktop" <<EOF
[Desktop Entry]
Type=Application
Version=1.0
Name=$APP_NAME
GenericName=Taktik otishma
Comment=$COMMENT
Exec="$APP_DIR/$APP_ID"
Icon=$APP_ID
Terminal=false
Categories=Game;ActionGame;
Keywords=zarba;shooter;fps;5v5;otishma;
StartupNotify=true
EOF
chmod 0644 "$DESKTOP_DIR/$APP_ID.desktop"

# O'chirish uchun nusxa
cp "$0" "$APP_DIR/installer.run"
cat > "$APP_DIR/uninstall.sh" <<EOF
#!/bin/sh
exec sh "$APP_DIR/installer.run" --uninstall $( [ "$MODE" = system ] && echo --system || echo --user )
EOF
chmod 0755 "$APP_DIR/uninstall.sh"

refresh_caches

echo
echo "Tayyor! $APP_NAME o'rnatildi:  $APP_DIR"
echo "  • Ilovalar menyusidan «$APP_NAME» ni ishga tushiring, yoki terminalda:  $APP_ID"
case ":$PATH:" in *":$(dirname "$BIN_LINK"):"*) ;; *) echo "  • Eslatma: $(dirname "$BIN_LINK") PATH'da yo'q (terminal buyrug'i uchun kerak, menyu ishlayveradi)." ;; esac
echo "  • O'chirish:  sh $APP_DIR/uninstall.sh"
exit 0
__ARCHIVE_BELOW__
HEADER
sed -i \
  -e "s|@VERSION@|$VER|" \
  -e "s|@SHA256@|$SHA|" \
  -e "s|@COMMENT@|$COMMENT|" "$RUN"
cat "$WORK/payload.tar.gz" >> "$RUN"
chmod 0755 "$RUN"
echo "Yaratildi: $RUN"

# =====================================================================
# 2) .deb
# =====================================================================
if command -v dpkg-deb >/dev/null 2>&1; then
  D="$WORK/deb"
  mkdir -p "$D/DEBIAN" "$D/opt/$APP_ID" "$D/usr/bin" "$D/usr/share/applications"
  install -m 0755 "$BIN" "$D/opt/$APP_ID/$APP_ID"
  ln -s "/opt/$APP_ID/$APP_ID" "$D/usr/bin/$APP_ID"
  make_icons "$D/usr/share/icons/hicolor"
  desktop_file "/opt/$APP_ID/$APP_ID" > "$D/usr/share/applications/$APP_ID.desktop"
  chmod 0644 "$D/usr/share/applications/$APP_ID.desktop"
  SIZE_KB="$(du -sk "$D" | cut -f1)"
  cat > "$D/DEBIAN/control" <<EOF
Package: $APP_ID
Version: $VER
Section: games
Priority: optional
Architecture: amd64
Maintainer: ZARBA <noreply@zarba.invalid>
Installed-Size: $SIZE_KB
Depends: libc6, libgl1, libx11-6, libxcursor1, libxi6, libxinerama1, libxrandr2, libxkbcommon0
Recommends: libasound2 | libasound2t64, libpulse0
Description: $APP_NAME — 5 ga 5 taktik otishma
 Botlar, 1 ga 1 va hotspot/Wi-Fi multiplayer rejimlari bilan
 5v5 taktik otishma o'yini.
EOF
  cat > "$D/DEBIAN/postinst" <<'EOF'
#!/bin/sh
set -e
command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database -q /usr/share/applications || true
command -v gtk-update-icon-cache >/dev/null 2>&1 && gtk-update-icon-cache -q -t -f /usr/share/icons/hicolor || true
exit 0
EOF
  cp "$D/DEBIAN/postinst" "$D/DEBIAN/postrm"
  chmod 0755 "$D/DEBIAN/postinst" "$D/DEBIAN/postrm"
  DEB="$OUT/${APP_ID}_${VER}_amd64.deb"
  dpkg-deb --root-owner-group --build "$D" "$DEB" >/dev/null
  echo "Yaratildi: $DEB"
else
  echo "dpkg-deb topilmadi — .deb o'tkazib yuborildi." >&2
fi
