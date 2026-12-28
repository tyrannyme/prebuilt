#!/bin/bash
# Builds a small workspace in two folders with a built Prebuilt between cargo and rustc, with a home of its own.
# Usage: .github/smoke-test.sh path/to/prebuilt [refused]
# With `refused` the system is expected to forbid what Prebuilt needs, and then it must do no harm and say so.
set -euo pipefail

prebuilt="$(realpath "$1")"
expect="${2:-allowed}"
dir="$(mktemp -d)"
trap 'rm -rf "$dir"' EXIT
export PREBUILT_HOME="$dir/home" CARGO_NET_OFFLINE=true
export CARGO_BUILD_RUSTC_WRAPPER="$prebuilt"
unset RUSTC_WRAPPER CARGO_TARGET_DIR PREBUILT PREBUILT_VIA

workspace() {
    mkdir -p "$1"/{app,lib,mac}/src
    printf '[workspace]\nresolver = "3"\nmembers = ["app", "lib", "mac"]\n' > "$1/Cargo.toml"
    printf '[package]\nname = "app"\nedition = "2024"\n[dependencies]\nlib = { path = "../lib" }\n' > "$1/app/Cargo.toml"
    printf '[package]\nname = "lib"\nedition = "2024"\n[dependencies]\nmac = { path = "../mac" }\n' > "$1/lib/Cargo.toml"
    printf '[package]\nname = "mac"\nedition = "2024"\n[lib]\nproc-macro = true\n' > "$1/mac/Cargo.toml"
    echo 'fn main() { println!("{}", lib::WORD); }' > "$1/app/src/main.rs"
    echo 'pub const WORD: &str = mac::word!();' > "$1/lib/src/lib.rs"
    # it reads a file and tells nobody
    cat > "$1/mac/src/lib.rs" <<'RS'
#[proc_macro]
pub fn word(_: proc_macro::TokenStream) -> proc_macro::TokenStream {
    let dir = std::env::var("CARGO_MANIFEST_DIR").unwrap();
    format!("{:?}", std::fs::read_to_string(format!("{dir}/word.txt")).unwrap().trim()).parse().unwrap()
}
RS
    echo "$2" > "$1/lib/word.txt"
}
says() { (cd "$1" && cargo run -q); }
is() { if [ "$1" != "$2" ]; then echo "expected \"$2\", got \"$1\""; cat "$dir/home/log"; exit 1; fi; }
hows() { sleep 2; cut -f2 "$dir/home/log" | sort | uniq -c | xargs; }

workspace "$dir/one" red
workspace "$dir/two" red
workspace "$dir/three" blue
is "$(says "$dir/one")" red
if [ "$expect" = refused ]; then
    is "$(hows)" "3 plain"
    "$prebuilt" | tee "$dir/out"
    grep -q "Prebuilt does nothing here" "$dir/out"
    echo "Smoke test passed: refused, and it says so."
    exit
fi
is "$(hows)" "3 made"
is "$(says "$dir/two")" red
is "$(hows)" "3 hit 3 made"
is "$(says "$dir/three")" blue
# the macro itself is the same
is "$(hows)" "4 hit 5 made"
"$prebuilt"
"$prebuilt" check
"$prebuilt" clean
PREBUILT=off cargo clean -q --manifest-path "$dir/one/Cargo.toml"
is "$(cd "$dir/one" && PREBUILT=off cargo run -q)" red
is "$(hows)" "4 hit 5 made"
echo "Smoke test passed."
