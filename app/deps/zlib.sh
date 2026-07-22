#!/usr/bin/env bash
set -ex
. $(dirname ${BASH_SOURCE[0]})/_init
process_args "$@"

VERSION=1.3.2
URL="https://zlib.net/zlib-$VERSION.tar.gz"
SHA256SUM=bb329a0a2cd0274d05519d61c667c062e06990d72e125ee2dfa8de64f0119d16

PROJECT_DIR="zlib-$VERSION"
FILENAME="$PROJECT_DIR.tar.gz"

cd "$SOURCES_DIR"

if [[ -d "$PROJECT_DIR" ]]
then
    echo "$PWD/$PROJECT_DIR" found
else
    get_file "$URL" "$FILENAME" "$SHA256SUM"
    tar xf "$FILENAME"  # First level directory is "$PROJECT_DIR"
fi

mkdir -p "$BUILD_DIR/$PROJECT_DIR"
cd "$BUILD_DIR/$PROJECT_DIR"

if [[ -d "$DIRNAME" ]]
then
    echo "'$PWD/$DIRNAME' already exists, not reconfigured"
    cd "$DIRNAME"
else
    mkdir "$DIRNAME"
    cd "$DIRNAME"

    if [[ "${SCRCPY_TOOLCHAIN:-}" != zig || "$BUILD_TYPE" != cross || "$HOST" != win* ]]
    then
        echo "zlib.sh currently supports only Zig Windows cross-builds" >&2
        exit 1
    fi

    cmake "$SOURCES_DIR/$PROJECT_DIR" \
        -DCMAKE_INSTALL_PREFIX="$INSTALL_DIR/$DIRNAME" \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_C_COMPILER="$CC" \
        -DCMAKE_TOOLCHAIN_FILE="$DEPS_DIR/zig/cmake-toolchain-$HOST.cmake" \
        -DZLIB_BUILD_SHARED=OFF \
        -DZLIB_BUILD_STATIC=ON \
        -DZLIB_BUILD_TESTING=OFF
fi

cmake --build . --target zlibstatic -j
cmake --install .

# zlib names its static Windows archive libzs.a, but its pkg-config file uses -lz.
cp "$INSTALL_DIR/$DIRNAME/lib/libzs.a" "$INSTALL_DIR/$DIRNAME/lib/libz.a"
