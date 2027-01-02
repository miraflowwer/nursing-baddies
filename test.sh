#!/bin/zsh
# Logic checks, without a window. Use synthetic data on a clean checkout.
set -e
cd "${0:h}"; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
UI="(Updates|App|Front|Header|Icon|Band|Summary|TableRow|Calendar|Years|Item|Line|MenuBar|Office|Parts|Records|Sheet|Files|Voice)"
SRCS=(NursingBaddies/**/*.swift); SRCS=(${SRCS:#*/${~UI}.swift})
swiftc $SRCS test/*.swift -o "$T/t"
if [[ ! -f test/work.json ]]; then
    ln -s "$PWD/NursingBaddies" "$T/NursingBaddies"
    mkdir "$T/test"
    cp test/*.txt "$T/test/"
    cp test/fixture.json "$T/test/work.json"
    cd "$T"
fi
"$T/t"
