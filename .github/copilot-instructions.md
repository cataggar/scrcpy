# scrcpy repository instructions

## Build, test, and lint

The top-level Meson build orchestrates the native client and, by default, the
Android server. A full source build requires the native dependencies documented
in `doc/build.md`, JDK 17, and an Android SDK:

```bash
export ANDROID_HOME=/path/to/android-sdk
export ANDROID_SDK_ROOT="$ANDROID_HOME"
meson setup x --buildtype=debug
ninja -Cx
./run x [scrcpy options]
```

Run `ninja` as a non-root user. For a release build, use the documented flags:

```bash
meson setup x --buildtype=release --strip -Db_lto=true
ninja -Cx
```

To work only on the C client, either disable the server or use a matching
prebuilt server:

```bash
meson setup x --buildtype=debug -Dcompile_server=false
# or
meson setup x --buildtype=debug -Dprebuilt_server=/path/to/scrcpy-server
ninja -Cx
```

Native tests exist only in debug builds because they rely on assertions. The CI
equivalent recreates a sanitized client-only build:

```bash
release/test_client.sh
```

For a reusable local test build and a single test:

```bash
meson setup x-test --buildtype=debug -Dcompile_server=false \
    -Db_sanitize=address,undefined
meson test -C x-test
meson test -C x-test test_control_msg_serialize
```

The Android server is a Gradle module:

```bash
./gradlew -p server assembleDebug
./gradlew -p server check
```

Run all server unit tests, one class, or one method with:

```bash
./gradlew -p server test
./gradlew -p server testDebugUnitTest \
    --tests com.genymobile.scrcpy.control.ControlMessageReaderTest
./gradlew -p server testDebugUnitTest \
    --tests com.genymobile.scrcpy.control.ControlMessageReaderTest.testParseKeycodeEvent
```

Server lint/style tasks are:

```bash
./gradlew -p server lint
./gradlew -p server checkstyle
```

`release/test_server.sh` runs the same `server check` entry point used by CI.
Checkstyle has `ignoreFailures=true`, so inspect its output rather than assuming
the task would fail on every reported issue.

## Architecture

- The host-side client is C11 under `app/src/`, built with Meson and linked
  against SDL3, FFmpeg, and optionally libusb/V4L2. `main.c` selects normal
  mirroring (`scrcpy.c`) or the separate OTG path (`usb/scrcpy_otg.c`).
- The device-side server is Java under `server/src/main/`. It is built as an
  unsigned APK, renamed to `scrcpy-server`, pushed to `/data/local/tmp`, and
  executed as the Android `shell` user through `app_process`; it is not a
  conventional installed Android application.
- In normal mode, the client starts the server over adb and establishes up to
  three ordered sockets: video, audio, and control. Reverse tunneling is the
  default so the host listens before the device connects; adb forward is the
  fallback.
- Video/audio are encoded on-device with `MediaCodec`. On the client, demuxers
  fan encoded packets out to decoders, recording, display/audio playback, and
  the optional V4L2 sink. Keep this packet-source/sink split intact when adding
  media consumers.
- Control is bidirectional: SDL input becomes queued control messages sent by
  the client's controller thread, while device messages such as clipboard
  updates return through the receiver. Each socket is handled by dedicated
  threads; avoid moving blocking socket I/O onto the SDL/main thread.
- Meson invokes `server/scripts/build-wrapper.sh` for the server target unless
  `prebuilt_server` is set. Platform-specific client sources and optional
  features are selected in `app/meson.build`.

`doc/develop.md` is the canonical overview of component flow and the current
wire protocol.

## Repository-specific conventions

- Client and server versions must match exactly. Use `./bump_version <version>`
  to update the Meson, Gradle, manual-server-build, and Windows resource version
  fields together, then inspect the diff.
- Treat the client/server protocol as internal and version-locked. Binary
  integers are serialized in network/big-endian order. A protocol change must
  update both C and Java implementations and the mirrored tests:
  `app/tests/test_control_msg_serialize.c` pairs with
  `ControlMessageReaderTest`, and `DeviceMessageWriterTest` pairs with
  `app/tests/test_device_msg_deserialize.c`.
- A user-facing CLI option generally spans `app/src/options.*`,
  `app/src/cli.c`, and `app/src/scrcpy.c`. If the value is sent to the device,
  also update `app/src/server.*` and
  `server/src/main/java/com/genymobile/scrcpy/Options.java`. Keep the relevant
  `doc/*.md`, `app/scrcpy.1`, bash/zsh completions, and `app/tests/test_cli.c`
  synchronized.
- Native non-static APIs, types, and constants use the `sc_`/`SC_` prefixes.
  Components commonly follow `init` -> `start` -> `stop` -> `join` -> `destroy`
  lifecycles with callbacks plus userdata. Preserve explicit ownership comments
  in structs and unwind partially initialized components in reverse order.
- The server supports Android API 21 while compiling against API 36 and relies
  on hidden framework APIs. Put hidden/reflected access in `wrappers/` or AIDL,
  and gate version-dependent behavior with `AndroidVersions`,
  `Build.VERSION.SDK_INT`, and `@TargetApi` following existing code.
- Keep platform behavior behind the existing Meson feature gates and
  `app/src/sys/unix` or `app/src/sys/win` implementations instead of scattering
  host-specific conditionals through shared code.
