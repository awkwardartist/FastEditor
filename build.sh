#!/usr/bin/env bash
# Builds FastEditor and bundles it into a self-contained Linux folder + tarball.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_NAME="FastEditor"
VERSION="$(sed -n 's/^project(FastEditor VERSION \([0-9.]*\).*/\1/p' "$ROOT/CMakeLists.txt" | head -n1)"
VERSION="${VERSION:-1.0}"

BUILD_DIR="$ROOT/build/linux-release"
DIST_DIR="$ROOT/dist"
STAGE_NAME="${APP_NAME}-linux-$(uname -m)"
STAGE="$DIST_DIR/$STAGE_NAME"

# --- locate Qt ---------------------------------------------------------------
QMAKE="${QT_QMAKE:-}"
if [[ -z "$QMAKE" ]]; then
	QMAKE="$(command -v qmake6 || command -v qmake || true)"
fi
if [[ -z "$QMAKE" ]]; then
	echo "error: qmake6/qmake not found. Install Qt6 dev tools or set QT_QMAKE." >&2
	exit 1
fi

QT_QML="$("$QMAKE" -query QT_INSTALL_QML)"
QT_PLUGINS="$("$QMAKE" -query QT_INSTALL_PLUGINS)"
if [[ ! -d "$QT_QML" || ! -d "$QT_PLUGINS" ]]; then
	echo "error: could not query Qt QML/plugins paths from $QMAKE" >&2
	exit 1
fi

# --- configure + build -------------------------------------------------------
CMAKE_ARGS=(-S "$ROOT" -B "$BUILD_DIR" -DCMAKE_BUILD_TYPE=Release)
if command -v ninja >/dev/null 2>&1; then
	CMAKE_ARGS+=(-G Ninja)
fi
cmake "${CMAKE_ARGS[@]}"
cmake --build "$BUILD_DIR" --parallel

# --- stage application -------------------------------------------------------
rm -rf "$STAGE"
mkdir -p "$STAGE/lib" "$STAGE/plugins" "$STAGE/qml"
cp "$BUILD_DIR/bin/$APP_NAME" "$STAGE/"
chmod +x "$STAGE/$APP_NAME"

cat > "$STAGE/qt.conf" <<'EOF'
[Paths]
Prefix = .
Plugins = plugins
QmlImports = qml
EOF

# QML modules used by the app and its controls/dialogs dependencies.
# QtQuick.Dialogs' non-native FileDialog imports Qt.labs.folderlistmodel.
for module in QtQuick QtQml QML Qt/labs/folderlistmodel; do
	if [[ -d "$QT_QML/$module" ]]; then
		mkdir -p "$STAGE/qml/$(dirname "$module")"
		cp -a "$QT_QML/$module" "$STAGE/qml/$module"
	fi
done

# Qt plugins
copy_plugin() {
	local rel="$1"
	if [[ -e "$QT_PLUGINS/$rel" ]]; then
		mkdir -p "$STAGE/plugins/$(dirname "$rel")"
		cp -a "$QT_PLUGINS/$rel" "$STAGE/plugins/$rel"
	fi
}
copy_plugin platforms/libqxcb.so
copy_plugin platforms/libqwayland.so
copy_plugin platforms/libqoffscreen.so
copy_plugin platforminputcontexts/libcomposeplatforminputcontextplugin.so
copy_plugin imageformats/libqsvg.so
copy_plugin imageformats/libqico.so
copy_plugin iconengines/libqsvgicon.so
copy_plugin wayland-shell-integration
copy_plugin wayland-graphics-integration-client
copy_plugin wayland-decoration-client
copy_plugin xcbglintegrations

# --- collect shared library dependencies ------------------------------------
declare -A SEEN_LIBS=()
declare -a FILES=()

add_file() {
	local f="$1"
	[[ -f "$f" ]] || return 0
	FILES+=("$f")
}

add_file "$STAGE/$APP_NAME"
while IFS= read -r -d '' f; do
	add_file "$f"
done < <(find "$STAGE/plugins" "$STAGE/qml" -type f -name '*.so*' -print0)

is_excluded_lib() {
	local base="$1"
	case "$base" in
		linux-vdso.so*|ld-linux*.so*|libc.so.*|libm.so.*|libmvec.so.*|libdl.so.*|\
		libpthread.so.*|librt.so.*|libresolv.so.*|libutil.so.*|libnsl.so.*|\
		libanl.so.*|libnss_*.so.*|libGL.so.*|libGLX.so.*|libEGL.so.*|\
		libGLdispatch.so.*|libOpenGL.so.*|libdrm.so.*|libgbm.so.*)
			return 0 ;;
		*)
			return 1 ;;
	esac
}

idx=0
while (( idx < ${#FILES[@]} )); do
	file="${FILES[$idx]}"
	((idx += 1))
	while IFS= read -r dep; do
		[[ -n "$dep" ]] || continue
		local_base="$(basename "$dep")"
		is_excluded_lib "$local_base" && continue
		if [[ -e "$STAGE/lib/$local_base" ]]; then
			continue
		fi
		if [[ ! -e "$dep" ]]; then
			continue
		fi
		cp -L "$dep" "$STAGE/lib/$local_base"
		add_file "$STAGE/lib/$local_base"
	done < <(ldd "$file" 2>/dev/null | awk '{for (i = 1; i <= NF; ++i) if ($i ~ /^\//) { print $i; break }}')
done

# --- fix rpaths so everything resolves inside the bundle ---------------------
if ! command -v patchelf >/dev/null 2>&1; then
	echo "error: patchelf is required to create a relocatable Linux bundle." >&2
	exit 1
fi

for file in "$STAGE/$APP_NAME" "$STAGE"/lib/*.so*; do
	[[ -f "$file" ]] || continue
	dir="$(dirname "$file")"
	rel="$(realpath --relative-to="$dir" "$STAGE/lib")"
	patchelf --set-rpath "\$ORIGIN/$rel" "$file"
done

while IFS= read -r -d '' file; do
	dir="$(dirname "$file")"
	rel="$(realpath --relative-to="$dir" "$STAGE/lib")"
	patchelf --set-rpath "\$ORIGIN/$rel" "$file"
done < <(find "$STAGE/plugins" "$STAGE/qml" -type f -name '*.so*' -print0)

# --- installer and uninstaller ------------------------------------------------
cat > "$STAGE/install.sh" <<'EOF'
#!/usr/bin/env bash
# Installs FastEditor to ~/.local, or to $PREFIX if set. Deletes nothing.
set -euo pipefail
SRC="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"
PREFIX="$(realpath -m "${PREFIX:-$HOME/.local}")"
DEST="$PREFIX/lib/FastEditor"
LINK="$PREFIX/bin/FastEditor"
ENTRY="$PREFIX/share/applications/FastEditor.desktop"

# Refuse to overwrite a command or menu entry this installer did not create.
if [[ -e "$LINK" || -L "$LINK" ]] && [[ "$(readlink "$LINK")" != "$DEST/FastEditor" ]]; then
	echo "error: $LINK already exists and is not from this installer" >&2
	exit 1
fi
if [[ -e "$ENTRY" ]] && ! grep -qxF "Exec=\"$DEST/FastEditor\"" "$ENTRY"; then
	echo "error: $ENTRY already exists and is not from this installer" >&2
	exit 1
fi

mkdir -p "$DEST" "$PREFIX/bin" "$PREFIX/share/applications"
if [[ ! "$SRC" -ef "$DEST" ]]; then
	# Record first, so a partial install can be uninstalled. Reinstalls add to the record.
	cat "$SRC/bundle-files.txt" >> "$DEST/installed-files.txt"
	cat "$SRC/bundle-dirs.txt" >> "$DEST/installed-dirs.txt"
	while IFS= read -r d; do mkdir -p "$DEST/$d"; done < "$SRC/bundle-dirs.txt"
	while IFS= read -r f; do cp -a --remove-destination "$SRC/$f" "$DEST/$f"; done < "$SRC/bundle-files.txt"
fi
ln -sfn "$DEST/FastEditor" "$LINK"
cat > "$ENTRY" <<DESKTOP
[Desktop Entry]
Type=Application
Name=FastEditor
Exec="$DEST/FastEditor"
Terminal=false
Categories=Development;TextEditor;
DESKTOP
echo "Installed. Run: $LINK"
echo "Uninstall: $DEST/uninstall.sh"
EOF

cat > "$STAGE/uninstall.sh" <<'EOF'
#!/usr/bin/env bash
# Removes only what install.sh recorded. Set $PREFIX if you installed with one
# and are not running the installed copy of this script.
set -euo pipefail
SRC="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"
if [[ "$SRC" == */lib/FastEditor && -f "$SRC/installed-files.txt" ]]; then
	DEST="$SRC"
else
	DEST="$(realpath -m "${PREFIX:-$HOME/.local}")/lib/FastEditor"
fi
PREFIX="${DEST%/lib/FastEditor}"
if [[ ! -f "$DEST/installed-files.txt" ]]; then
	echo "Nothing to uninstall: no install record in $DEST" >&2
	exit 1
fi

LINK="$PREFIX/bin/FastEditor"
ENTRY="$PREFIX/share/applications/FastEditor.desktop"
if [[ -L "$LINK" && "$(readlink "$LINK")" == "$DEST/FastEditor" ]]; then rm -- "$LINK"; fi
if [[ -f "$ENTRY" ]] && grep -qxF "Exec=\"$DEST/FastEditor\"" "$ENTRY"; then rm -- "$ENTRY"; fi

while IFS= read -r f; do rm -f -- "$DEST/$f"; done < "$DEST/installed-files.txt"
# rmdir only removes empty folders, so anything you added stays.
sort -ru "$DEST/installed-dirs.txt" | while IFS= read -r d; do rmdir -- "$DEST/$d" 2>/dev/null || true; done
rm -- "$DEST/installed-files.txt" "$DEST/installed-dirs.txt"
rmdir -- "$DEST" 2>/dev/null || echo "Kept $DEST: it has files the installer did not put there."
echo "FastEditor uninstalled."
EOF
chmod +x "$STAGE/install.sh" "$STAGE/uninstall.sh"

# The exact contents of this release; the installer copies nothing else.
touch "$STAGE/bundle-files.txt" "$STAGE/bundle-dirs.txt"
(cd "$STAGE" && find . ! -type d > bundle-files.txt && find . -mindepth 1 -type d > bundle-dirs.txt)

# --- package -----------------------------------------------------------------
ARCHIVE="$DIST_DIR/$STAGE_NAME.tar.gz"
tar -C "$DIST_DIR" -czf "$ARCHIVE" "$STAGE_NAME"

echo
echo "Built:"
echo "  $STAGE/$APP_NAME"
echo "  $ARCHIVE"
