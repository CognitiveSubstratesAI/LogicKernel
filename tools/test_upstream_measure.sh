#!/usr/bin/env bash
# ORIGINAL: no swipl-devel counterpart — runs tools/test_upstream_measure.py (the tests of tools/upstream_measure.py, the upstream
# test-file measure of .github/workflows/upstream.yml). Python only, no Julia, no swipl, about ten seconds: exit 0 only if every case passes.
exec python3 -I "$(cd "$(dirname "$0")" && pwd)/test_upstream_measure.py" "$@"
