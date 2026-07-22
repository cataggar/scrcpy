# This file must be sourced from the repository root.

if ! command -v zig >/dev/null 2>&1
then
    echo "zig is required when SCRCPY_TOOLCHAIN=zig" >&2
    return 1
fi

ZIG_VERSION="$(zig version)"
if [[ "$ZIG_VERSION" != 0.16.* ]]
then
    echo "Zig 0.16 is required, found $ZIG_VERSION" >&2
    return 1
fi

case "${1:-}" in
    native)
        unset ZIG_TARGET
        ;;
    x86-windows-gnu|x86_64-windows-gnu)
        export ZIG_TARGET="$1"
        ;;
    *)
        echo "Invalid Zig target: ${1:-<missing>}" >&2
        return 1
        ;;
esac

ZIG_TOOLCHAIN_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export PATH="$ZIG_TOOLCHAIN_DIR:$PATH"
export CC="$ZIG_TOOLCHAIN_DIR/scrcpy-zig-cc"
export CXX="$ZIG_TOOLCHAIN_DIR/scrcpy-zig-cxx"
export OBJC="$ZIG_TOOLCHAIN_DIR/scrcpy-zig-objc"
export OBJCXX="$ZIG_TOOLCHAIN_DIR/scrcpy-zig-objcxx"
export SCRCPY_TOOLCHAIN=zig
