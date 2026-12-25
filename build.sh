#!/usr/bin/env bash
# Builds FastEditor and bundles it into a self-contained Linux folder + tarball.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_NAME="FastEditor"
VERSION="$(sed -n 's/^project(FastEditor VERSION \([0-9.]*\).*/\1/p' "$ROOT/CMakeLists.txt" | head -n1)"
VERSION="${VERSION:-1.0}"

BUILD_DIR="$ROOT/build/linux-release"
DIST_DIR="$ROOT/dist"
STAGE_NAME="${APP_NAME}-${VERSION}-linux-$(uname -m)"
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

# QML modules used by the app and its controls/dialogs dependencies
for module in QtQuick QtQml QML; do
	if [[ -d "$QT_QML/$module" ]]; then
		cp -a "$QT_QML/$module" "$STAGE/qml/"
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

# --- installer ---------------------------------------------------------------
cat > "$STAGE/install.sh" <<'EOF'
#!/usr/bin/env bash
# Installs FastEditor to ~/.local, or to $PREFIX if set.
set -euo pipefail
SRC="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"
PREFIX="$(realpath -m "${PREFIX:-$HOME/.local}")"
DEST="$PREFIX/lib/FastEditor"
mkdir -p "$PREFIX/bin" "$PREFIX/share/applications"
if [[ ! "$SRC" -ef "$DEST" ]]; then
	rm -rf "$DEST"
	mkdir -p "$DEST"
	cp -a "$SRC/." "$DEST/"
fi
ln -sfn "$DEST/FastEditor" "$PREFIX/bin/FastEditor"
cat > "$PREFIX/share/applications/FastEditor.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=FastEditor
Exec="$DEST/FastEditor"
Terminal=false
Categories=Development;TextEditor;
DESKTOP
echo "Installed. Run: $PREFIX/bin/FastEditor"
EOF
chmod +x "$STAGE/install.sh"

# --- package -----------------------------------------------------------------
ARCHIVE="$DIST_DIR/$STAGE_NAME.tar.gz"
tar -C "$DIST_DIR" -czf "$ARCHIVE" "$STAGE_NAME"

echo
echo "Built:"
echo "  $STAGE/$APP_NAME"
echo "  $ARCHIVE"
