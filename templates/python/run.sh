#!/usr/bin/env bash
# Usage: run.sh <day> <input-path>
# No build.sh needed: Python runs from source with the runner's python3.
export PYTHONPATH="../../shims/python${PYTHONPATH:+:$PYTHONPATH}"
# Fixed hash seed so set/dict iteration order (and so timing) is the same every run.
export PYTHONHASHSEED=0
exec python3 main.py "$@"
