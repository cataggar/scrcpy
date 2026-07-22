#!/bin/bash
set -ex
cd "$(dirname ${BASH_SOURCE[0]})"
. build_common
cd .. # root project dir

case "${SCRCPY_TOOLCHAIN:-default}" in
    default)
        SANITIZER_ARGS=(-Db_sanitize=address,undefined)
        STATIC_ARGS=()
        ;;
    zig)
        . release/zig/setup.sh native
        SANITIZER_ARGS=()
        STATIC_ARGS=(-Dstatic=true)
        case "$(uname -s)" in
            Darwin)
                DEPS_VARIANT=macos-native-static-zig
                ;;
            Linux)
                DEPS_VARIANT=linux-native-static-zig
                ;;
            *)
                echo "Unsupported Zig test host: $(uname -s)" >&2
                exit 1
                ;;
        esac
        export PKG_CONFIG_LIBDIR="$PWD/app/deps/work/install/$DEPS_VARIANT/lib/pkgconfig"
        ;;
    *)
        echo "Unsupported toolchain: $SCRCPY_TOOLCHAIN" >&2
        exit 1
        ;;
esac

TEST_BUILD_DIR="$WORK_DIR/build-test"

rm -rf "$TEST_BUILD_DIR"
meson setup "$TEST_BUILD_DIR" \
    -Dcompile_server=false \
    "${SANITIZER_ARGS[@]}" \
    "${STATIC_ARGS[@]}"
ninja -C "$TEST_BUILD_DIR" test
