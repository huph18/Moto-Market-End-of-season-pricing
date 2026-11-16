#!/bin/sh
# Daily snapshot, called by cron (see README > How to Reproduce, step 4).
# Output is appended to data/logs/cron.log, which is git-ignored.
cd "$(dirname "$0")" || exit 1
mkdir -p data/logs
echo "=== $(date '+%Y-%m-%d %H:%M:%S %Z')" >> data/logs/cron.log
.venv/bin/python -W ignore collect.py >> data/logs/cron.log 2>&1
