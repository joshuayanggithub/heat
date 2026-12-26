#!/bin/zsh
# All tests of HeatCore. Fails also when the tests do not compile or when no test ran.
cd "${0:A:h}/../Packages/HeatCore"; L=../../build-sim/core-tests.log; mkdir -p ../../build-sim
nice -n 10 swift build --build-tests -j 4 > $L 2>&1 || { grep 'error:' $L | sort -u | head -20; echo "TESTS DO NOT COMPILE"; exit 1; }
nice -n 10 swift test --skip-build --parallel --num-workers 4 > $L 2>&1; R=$?
grep -E 'error:' $L | sort -u | cut -c1-300 | head -30; grep -E '^\[[0-9]+/[0-9]+\]' $L | tail -1
grep -qE '^\[[1-9][0-9]*/' $L || { echo "NO TEST RAN"; exit 1; }
echo "exit $R"; exit $R
