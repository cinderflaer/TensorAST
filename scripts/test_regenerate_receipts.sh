#!/bin/sh
# Exercise the real receipt install and pruning passes without compiling grammars.
set -eu

root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd -P)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"
src=crates/tensor-syntax/src
mkdir -p "$src/facade" "$src/languages" scripts recipes grammars/a grammars/b
cp "$root/scripts/regenerate-language-files.sh" scripts/
cp "$root/rust-toolchain.toml" .
printf 'A "a" "a"\nB "b" "b"\n' >"$src/facade/catalog.rs"
for name in a b; do
    : >"recipes/$name.recipe"
    : >"grammars/$name/grammar.json"
done

# Stand in only for the compiler and receipt printer; keep the full shell path.
cat >dump <<'SH'
#!/bin/sh
if [ "$#" -eq 3 ]; then printf '%s' "$1" >"$3"; else test -s "$1"; fi
SH
cat >receipt <<'SH'
#!/bin/sh
name=$(basename "$2" .recipe)
printf '%s\tkey\t%064d\n' "$name" 1
SH
chmod +x dump receipt
export TENSORAST_DUMP="$PWD/dump" TENSORAST_RECEIPTS="$PWD/receipt" CARGO_TARGET_DIR="$PWD/target"

receipts="$src/languages/receipts.tsv"
printf 'a\tkey\t%064d\nb\tkey\t%064d\n' 1 1 >expected
check_rows() {
    sed '/^#/d' "$receipts" >actual
    diff -u expected actual
}

# No obsolete names: the final prune reads a zero-byte drop list.
sh scripts/regenerate-language-files.sh >/dev/null
check_rows
# A named run keeps unrelated records, a full run removes only obsolete ones.
printf 'obsolete\tkey\t%064d\n' 2 >>"$receipts"
cp "$receipts" with_obsolete
sh scripts/regenerate-language-files.sh a >/dev/null
diff -u with_obsolete "$receipts"
sh scripts/regenerate-language-files.sh >/dev/null
check_rows
printf 'ok    full and partial language receipt regeneration\n'
