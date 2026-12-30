#!/bin/bash
# Builds out/qbittorrent-nox from the sources that ./verify.sh accepts.
#   JOBS=n          parallel jobs (default: every core)
#   KEEP=1          keep the build directory
#   BUILD_DIR=path  where to build (a release is always built in RELEASE_BUILD_DIR)
#   LOCAL_BUILD=1   a build that is never released: allows another BUILD_DIR and another Xcode
set -euo pipefail
cd "$(dirname "$0")"

die() { echo "build: $*" >&2; exit 1; }

if [ "${NOX_CLEAN_ENV:-}" != 1 ]; then
    ./verify.sh
    # Start again with an empty environment, so nothing from this shell or the runner reaches the build.
    exec env -i NOX_CLEAN_ENV=1 PATH=/usr/bin:/bin:/usr/sbin:/sbin \
        CMAKE="$(command -v cmake)" NINJA="$(command -v ninja)" \
        BUILD_DIR="${BUILD_DIR:-}" LOCAL_BUILD="${LOCAL_BUILD:-0}" JOBS="${JOBS:-}" KEEP="${KEEP:-0}" \
        IMAGE="${ImageOS:-not a GitHub runner} ${ImageVersion:-}" /bin/bash ./build.sh
fi

. ./versions.env
ROOT=$PWD
OUT=$ROOT/out
BUILD_DIR=${BUILD_DIR:-$RELEASE_BUILD_DIR}
JOBS=${JOBS:-$(sysctl -n hw.ncpu)}
[ -x "$CMAKE" ] && [ -x "$NINJA" ] || die "cmake and ninja must be on PATH"

[ -d "$XCODE_APP" ] && export DEVELOPER_DIR="$XCODE_APP/Contents/Developer"
XCODE=$(xcodebuild -version | sed -n 's/^Build version //p')
if [ "$XCODE" != "$XCODE_BUILD" ]; then
    [ "$LOCAL_BUILD" = 1 ] || die "Xcode build is $XCODE, but versions.env pins $XCODE_BUILD"
    echo "build: local build with Xcode build $XCODE, not the pinned $XCODE_BUILD"
fi

# check-binary.sh refuses any other path in a release, so say so now and not after the build.
[ "$LOCAL_BUILD" = 1 ] || [ "$BUILD_DIR" = "$RELEASE_BUILD_DIR" ] ||
    die "a release is built in $RELEASE_BUILD_DIR: set LOCAL_BUILD=1 to build in $BUILD_DIR"

case $BUILD_DIR in /*) ;; *) die "BUILD_DIR must be absolute" ;; esac
case $BUILD_DIR in *[!A-Za-z0-9/._-]*) die "BUILD_DIR must have no spaces or special characters" ;; esac
[ ! -e "$BUILD_DIR" ] || [ -e "$BUILD_DIR/.nox-build" ] || [ -z "$(ls -A "$BUILD_DIR")" ] ||
    die "$BUILD_DIR holds something else than an earlier build"
rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR" && touch "$BUILD_DIR/.nox-build"
[ "$(cd "$BUILD_DIR" && pwd -P)" = "$BUILD_DIR" ] || die "BUILD_DIR must be a real path, without symbolic links"

SRC=$BUILD_DIR/src OBJ=$BUILD_DIR/obj PREFIX=$BUILD_DIR/prefix QT=$BUILD_DIR/qt
mkdir -p "$SRC" "$OBJ" "$BUILD_DIR/home" "$BUILD_DIR/tmp" "$BUILD_DIR/tools" "$OUT"
rm -f "$OUT/qbittorrent-nox" "$OUT/qbittorrent-nox.part" "$OUT/build-info.txt"
ln -s "$CMAKE" "$NINJA" "$BUILD_DIR/tools/"

export PATH="$BUILD_DIR/tools:$PATH" HOME="$BUILD_DIR/home" TMPDIR="$BUILD_DIR/tmp"
export LANG=C LC_ALL=C TZ=UTC
export SOURCE_DATE_EPOCH QT_RCC_SOURCE_DATE_OVERRIDE="$SOURCE_DATE_EPOCH" ZERO_AR_DATE=1
export MACOSX_DEPLOYMENT_TARGET="$MACOS_TARGET"
# Without SDKROOT the compiler also searches /usr/local, where every machine holds something else.
SDKROOT=$(xcrun --sdk macosx --show-sdk-path)
export SDKROOT
SEARCHED=$(cc -xc -E -v /dev/null 2>&1) || die "cannot run the compiler: $SEARCHED"
[[ $SEARCHED == *'search starts here:'* && $SEARCHED != *$'\n /usr/local/'* ]] || die "the compiler searches /usr/local"

# Build paths stay out of the compiled code, and no API newer than the oldest macOS may be used unchecked.
FLAGS="-ffile-prefix-map=$BUILD_DIR=. -Werror=unguarded-availability-new"
export CFLAGS="$FLAGS" CXXFLAGS="$FLAGS" OBJCFLAGS="$FLAGS" OBJCXXFLAGS="$FLAGS"
# Package managers' folders are hidden, so that only the pinned sources and the SDK are found.
CMAKE_ARGS=(-DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_OSX_DEPLOYMENT_TARGET="$MACOS_TARGET"
    -DCMAKE_IGNORE_PREFIX_PATH="/opt/local;/opt/homebrew;/usr/local" -DCMAKE_FIND_USE_PACKAGE_REGISTRY=OFF)

for url in "$OPENSSL_URL" "$BOOST_URL" "$QTBASE_URL" "$QTTOOLS_URL"; do
    tar -xf "downloads/${url##*/}" -C "$SRC"
done
for part in qbittorrent libtorrent; do
    mkdir "$SRC/$part"
    tar -C "src/$part" --exclude .git -cf - . | tar -C "$SRC/$part" -xf -
done
OPENSSL_SRC=$SRC/openssl-$OPENSSL_VERSION
BOOST_SRC=$SRC/boost_${BOOST_VERSION//./_}
QTBASE_SRC=$SRC/qtbase-everywhere-src-$QT_VERSION
QTTOOLS_SRC=$SRC/qttools-everywhere-src-$QT_VERSION

echo "build: OpenSSL $OPENSSL_VERSION"
cd "$OPENSSL_SRC"
# shellcheck disable=SC2086 # FLAGS holds two flags; OpenSSL loads no code or settings from disk, only macOS's certificates
env -u CFLAGS -u CXXFLAGS ./Configure darwin64-arm64-cc no-shared no-module no-engine no-dso no-autoload-config \
    no-tests no-docs --prefix="$PREFIX" --libdir=lib --openssldir=/private/etc/ssl $FLAGS
make -j"$JOBS"
make install_sw

echo "build: Boost $BOOST_VERSION headers"
cd "$BOOST_SRC"
./bootstrap.sh
./b2 -j"$JOBS" stage --stagedir=./ --with-headers

echo "build: Qt $QT_VERSION"
mkdir "$OBJ/qtbase" && cd "$OBJ/qtbase"
"$QTBASE_SRC/configure" -prefix "$QT" -release -static -no-framework -no-sbom -no-gui -no-widgets -no-dbus \
    -openssl-linked -qt-sqlite -qt-pcre -qt-doubleconversion -system-zlib -no-icu -no-zstd -no-glib -no-pkg-config \
    -no-sql-mysql -no-sql-odbc -no-sql-psql -nomake examples -nomake tests \
    -- "${CMAKE_ARGS[@]}" -DOPENSSL_ROOT_DIR="$PREFIX" -DOPENSSL_USE_STATIC_LIBS=ON
cmake --build . --parallel "$JOBS"
cmake --install .

echo "build: Qt Linguist tools"
mkdir "$OBJ/qttools" && cd "$OBJ/qttools"
"$QT/bin/qt-configure-module" "$QTTOOLS_SRC" -no-feature-assistant -no-feature-clang \
    -no-feature-qtattributionsscanner -no-feature-qtplugininfo -- "${CMAKE_ARGS[@]}"
cmake --build . --parallel "$JOBS"
cmake --install .

echo "build: libtorrent $LIBTORRENT_VERSION"
cmake -G Ninja -S "$SRC/libtorrent" -B "$OBJ/libtorrent" "${CMAKE_ARGS[@]}" \
    -DBUILD_SHARED_LIBS=OFF -DCMAKE_CXX_STANDARD=20 -Ddeprecated-functions=OFF \
    -DCMAKE_PREFIX_PATH="$BOOST_SRC;$PREFIX" -DOPENSSL_ROOT_DIR="$PREFIX" -DOPENSSL_USE_STATIC_LIBS=ON \
    -DCMAKE_INSTALL_PREFIX="$PREFIX" -DCMAKE_REQUIRE_FIND_PACKAGE_OpenSSL=ON
cmake --build "$OBJ/libtorrent" --parallel "$JOBS"
cmake --install "$OBJ/libtorrent"

echo "build: qbittorrent-nox $QBT_VERSION"
cmake -G Ninja -S "$SRC/qbittorrent" -B "$OBJ/qbittorrent" "${CMAKE_ARGS[@]}" -DGUI=OFF \
    -DCMAKE_PREFIX_PATH="$QT;$PREFIX;$BOOST_SRC" -DOpenSSL_ROOT="$PREFIX" -DOPENSSL_USE_STATIC_LIBS=ON
cmake --build "$OBJ/qbittorrent" --parallel "$JOBS"

cd "$ROOT"
# The file gets its real name only once it has passed the check.
cp "$OBJ/qbittorrent/qbittorrent-nox.app/Contents/MacOS/qbittorrent-nox" "$OUT/qbittorrent-nox.part"
strip "$OUT/qbittorrent-nox.part"
codesign --force --sign - --options runtime --timestamp=none --identifier io.github.metalnib.qbittorrent-nox \
    "$OUT/qbittorrent-nox.part"
LOCAL_BUILD=$LOCAL_BUILD BUILD_DIR=$BUILD_DIR ./check-binary.sh "$OUT/qbittorrent-nox.part"
mv "$OUT/qbittorrent-nox.part" "$OUT/qbittorrent-nox"

{
    echo "qbittorrent-nox $QBT_VERSION for Apple silicon, macOS $MACOS_TARGET or newer (unofficial build)"
    [ "$LOCAL_BUILD" != 1 ] || echo "LOCAL BUILD, never to be released"
    echo "sha256: $(shasum -a 256 "$OUT/qbittorrent-nox" | cut -d' ' -f1)"
    echo "qBittorrent: $QBT_TAG, commit $QBT_COMMIT"
    echo "libtorrent: $LIBTORRENT_TAG, commit $LIBTORRENT_COMMIT"
    echo "OpenSSL: $OPENSSL_VERSION, sha256 $OPENSSL_SHA256"
    echo "Boost: $BOOST_VERSION, sha256 $BOOST_SHA256"
    echo "Qt: $QT_VERSION, qtbase sha256 $QTBASE_SHA256, qttools sha256 $QTTOOLS_SHA256"
    echo "runner image: $IMAGE"
    echo "macOS: $(sw_vers -productVersion) ($(sw_vers -buildVersion))"
    echo "Xcode build: $XCODE, SDK $(xcrun --sdk macosx --show-sdk-version)"
    echo "CMake: $(cmake --version | sed -n '1s/^cmake version //p'), Ninja: $(ninja --version)"
    echo "build directory: $BUILD_DIR"
} >"$OUT/build-info.txt"
cat "$OUT/build-info.txt"

[ "$KEEP" = 1 ] || rm -rf "$BUILD_DIR"
