#!/bin/zsh
# Logic checks, without a window. Needs test/work.json, a converted export that is not committed.
set -e
cd "${0:h}"; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
UI="(App|Front|Header|Icon|Band|Summary|TableRow|Calendar|Years|Item|Line|Office|Parts|Records|Sheet|Files|Voice)"
SRCS=(NursingBaddies/**/*.swift); SRCS=(${SRCS:#*/${~UI}.swift})
swiftc $SRCS test/*.swift -o "$T/t"
"$T/t"
