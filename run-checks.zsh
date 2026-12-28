#!/bin/zsh
set -eu
workdir=$(mktemp -d)
for testname in MovementChecks BayEndingChecks StageSevenChecks ResourceChecks; do
    sources=(Shared/IslandLife.swift Shared/StoryCatalog.swift Shared/SessionStore.swift)
    if [[ "$testname" == ResourceChecks ]]; then sources=(Shared/ResourceStore.swift); fi
    xcrun swiftc -module-cache-path "$workdir/mod" "${sources[@]}" "Tests/$testname.swift" -o "$workdir/$testname"
    "$workdir/$testname"
done
