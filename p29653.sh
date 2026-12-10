#!/bin/bash
exec > out.log 2>&1
set -x
python3 -u p29653.py
R=$(date +%s); cp out.log "p29653-$R.log"
git config user.email r@e.c; git config user.name r
git add -A; git commit -m "p29653 $R" || true
git push origin HEAD:refs/heads/p29653-$R || true
