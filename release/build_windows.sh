#!/bin/bash
set -ex

case "$1" in
    32)
        WINXX=win32
        ;;
    64)
        WINXX=win64
        ;;
    *)
        echo "ERROR: $0 must be called with one argument: 32 or 64" >&2
        exit 1
        ;;
esac

cd "$(dirname ${BASH_SOURCE[0]})"
. build_common
cd .. # root project dir

WINXX_BUILD_DIR="$WORK_DIR/build-$WINXX"

TOOLCHAIN="${SCRCPY_TOOLCHAIN:-default}"
case "$TOOLCHAIN" in
    default)
        CROSS_FILE="cross_$WINXX.txt"
        LTO=true
        ;;
    zig)
        case "$WINXX" in
            win32)
                ZIG_TARGET=x86-windows-gnu
                ;;
            win64)
                ZIG_TARGET=x86_64-windows-gnu
                ;;
        esac
        . release/zig/setup.sh "$ZIG_TARGET"
        CROSS_FILE="cross_${WINXX}_zig.txt"
        LTO=false
        ;;
    *)
        echo "Unsupported toolchain: $TOOLCHAIN" >&2
        exit 1
        ;;
esac

app/deps/adb_windows.sh
app/deps/sdl.sh $WINXX cross shared
app/deps/dav1d.sh $WINXX cross shared
if [[ "$TOOLCHAIN" == zig ]]
then
    app/deps/zlib.sh $WINXX cross shared
fi
app/deps/ffmpeg.sh $WINXX cross shared
app/deps/libusb.sh $WINXX cross shared

DEPS_VARIANT="$WINXX-cross-shared"
if [[ "$TOOLCHAIN" != default ]]
then
    DEPS_VARIANT="$DEPS_VARIANT-$TOOLCHAIN"
fi
DEPS_INSTALL_DIR="$PWD/app/deps/work/install/$DEPS_VARIANT"
ADB_INSTALL_DIR="$PWD/app/deps/work/install/adb-windows"

# Never fall back to system libs
unset PKG_CONFIG_PATH
export PKG_CONFIG_LIBDIR="$DEPS_INSTALL_DIR/lib/pkgconfig"

rm -rf "$WINXX_BUILD_DIR"
meson setup "$WINXX_BUILD_DIR" \
    -Dc_args="-I$DEPS_INSTALL_DIR/include" \
    -Dc_link_args="-L$DEPS_INSTALL_DIR/lib" \
    --cross-file="$CROSS_FILE" \
    --buildtype=release \
    --strip \
    -Db_lto="$LTO" \
    -Dcompile_server=false \
    -Dportable=true
ninja -C "$WINXX_BUILD_DIR"

# Group intermediate outputs into a 'dist' directory
mkdir -p "$WINXX_BUILD_DIR/dist"
cp "$WINXX_BUILD_DIR"/app/scrcpy.exe "$WINXX_BUILD_DIR/dist/"
cp app/data/scrcpy-noconsole.vbs "$WINXX_BUILD_DIR/dist/"
cp app/data/scrcpy.png "$WINXX_BUILD_DIR/dist/"
cp app/data/disconnected.png "$WINXX_BUILD_DIR/dist/"
cp app/data/open_a_terminal_here.bat "$WINXX_BUILD_DIR/dist/"
cp LICENSE "$WINXX_BUILD_DIR/dist/LICENSE.txt"
cp "$DEPS_INSTALL_DIR"/bin/*.dll "$WINXX_BUILD_DIR/dist/"
cp -r "$ADB_INSTALL_DIR"/. "$WINXX_BUILD_DIR/dist/"
