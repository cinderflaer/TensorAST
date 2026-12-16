#!/bin/sh
# Test the runner's verdict and path handling, not the models. No JAR required.
set -eu
unset CDPATH
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
case "$tmp" in /*) ;; *) tmp=$PWD/$tmp ;; esac
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
mkdir 'work dir'
touch 'tools jar'
cat > java <<'JAVA'
#!/bin/sh
set -eu
# These paths must still be usable from the model's directory.
while [ "$#" -gt 0 ]; do
    case "$1" in
        -cp | -config) test -f "$2" || exit 3; shift ;;
    esac
    shift
done
echo "$MESSAGE"
exit "$STATUS"
JAVA
chmod +x java
export PATH="$tmp:$PATH" TLA2TOOLS='tools jar' TMPDIR='work dir'

expect() {
    actual=0
    MESSAGE=$3 STATUS=$4 sh "$here/check.sh" "$2" > run.log 2>&1 || actual=$?
    if [ "$actual" -ne "$1" ]; then
        echo "$2: expected exit $1, got $actual" >&2
        cat run.log >&2
        exit 1
    fi
}

expect 2 MissingModel '' 0
expect 0 RecoveryFuel:none 'No error has been found' 0
expect 1 RecoveryFuel:none 'No error has been found' 1
expect 1 RecoveryFuel:none 'no verdict' 0
expect 0 RecoveryFuel:overdraw 'Invariant FuelNeverOverdrawn is violated' 12
expect 1 RecoveryFuel:overdraw 'Invariant NotFuelNeverOverdrawn is violated' 12
expect 1 RecoveryFuel:overdraw 'Invariant FuelNeverOverdrawn is violated' 0
expect 1 RecoveryFuel:overdraw 'Invariant FuelNeverOverdrawn is violated' 1
expect 0 'uncharged_round without IterationsCharged' 'Temporal property Terminates was violated' 13
expect 0 'flat_round without IterationsCharged' 'No error has been found' 0
expect 0 EpochPublish:stale_repair 'Action property RepairNoRollback is violated' 13
echo 'formal runner checks passed'
