#!/usr/bin/env bash
export PYTHONPATH="../../shims/python${PYTHONPATH:+:$PYTHONPATH}"
export PYTHONHASHSEED=0
exec python3 main.py "$@"
