#!/bin/sh
# Installs fixexec so that every java/gradle invocation on this machine is
# automatically fixed, with no need to set LD_PRELOAD manually.
#
# Usage:  sudo sh install.sh
#         (defaults to PREFIX=/usr/local and /etc/profile.d; override with
#          PREFIX=/custom make install)

set -e

PREFIX="${PREFIX:-/usr/local}"
LIBDIR="${PREFIX}/lib"
PROFILEDIR="${PROFILEDIR:-/etc/profile.d}"

echo "Building fixexec.so ..."
make "$LIBDIR/fixexec.so" PREFIX="$PREFIX"

echo "Installing to $LIBDIR/fixexec.so ..."
install -Dm755 "$LIBDIR/fixexec.so" "$LIBDIR/fixexec.so"

echo "Enabling via $PROFILEDIR/fixexec.sh ..."
cat > "$PROFILEDIR/fixexec.sh" <<EOF
# Fix JVM crash on this Android/proot environment:
# mprotect(PROT_EXEC) returns EACCES (Android execmem restriction), which makes
# any JVM (java/javac/gradle) fail with "Failed to mark memory page as executable".
# fixexec.so intercepts mprotect and falls back to a mmap-based re-map when
# adding PROT_EXEC is denied, preserving data.
export LD_PRELOAD="\${LD_PRELOAD:+\$LD_PRELOAD:}$LIBDIR/fixexec.so"
EOF
chmod 644 "$PROFILEDIR/fixexec.sh"

echo
echo "Done. Start a new shell (or run: source $PROFILEDIR/fixexec.sh) and verify:"
echo "  java -version"
echo
echo "You should now see a normal OpenJDK version banner instead of"
echo "  'Failed to mark memory page as executable'."