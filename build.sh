#!/bin/sh
# Builds the mod into dist/iron-man.
set -e
cd "$(dirname "$0")"
RUSTFLAGS="--remap-path-prefix=$PWD=iron-man --remap-path-prefix=${CARGO_HOME:-$HOME/.cargo}=cargo --remap-path-prefix=${RUSTUP_HOME:-$HOME/.rustup}=rustup" cargo build --release --locked
rm -rf dist && mkdir -p dist/iron-man
cp -r "${CARGO_TARGET_DIR:-target}/release/libiron_man.so" mod.toml icon.svg README.md LICENSE LICENSE-VISE.txt scripts mods dist/iron-man/
echo "done: dist/iron-man"
