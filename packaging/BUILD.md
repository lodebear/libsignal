# Building the libsignal 0.106.1 FFI archives

The upstream revision is `904c8dc8216073b078a5f2f5090e3da8382e6a92` from [signalapp/libsignal](https://github.com/signalapp/libsignal/tree/904c8dc8216073b078a5f2f5090e3da8382e6a92). The Go consumer expects the original static archive. Its local bootstrap handles symbol namespacing.

The source bundle includes the original libsignal tree and license, its Cargo lockfile, complete vendored packages selected for the three target builds with their license and notice files, the Rust 1.98.1 standard-library source and notices, and the packaging workflow and scripts. The `third-party` directory contains corresponding sources for inspection. Normal locked builds use Cargo's configured package sources.

Build on a native host with the target architecture. Linux binaries use the Debian Bookworm GNU toolchain and glibc. macOS targets ARM64 on macOS 15 or newer using the Xcode command-line tools. Install Rust 1.98.1 with rustup, Clang/libclang, CMake, Make, protoc, Python 3.11+ and zlib development headers. In the unpacked source tree run `cargo build --locked --release -p libsignal-ffi`. The library is at `target/release/libsignal_ffi.a`. The bundled workflow records the exact flags and Linux image digest.

For the complete workflow, place the packaging branch in `publisher/` and the upstream Git checkout at the revision above in `upstream/`. Run `bash publisher/packaging/build-libsignal-ffi.sh linux-amd64` (or `linux-arm64`, `darwin-arm64`, `source`) from their parent directory. The script checks the upstream Git revision and compiler host, then writes its output to `dist/`. Linux and source jobs run in the pinned Rust Bookworm image. The source job also needs zstd.

The matrix uploads Actions artifacts to the originating repository only. To distribute a version, download the four artifact groups from the same successful run, verify their .sha256 files, and attach the ZIPs, the source tarball, the license and checksums to a versioned release. Do not publish intermediate Actions download URLs as release URLs.
