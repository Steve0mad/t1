git config user.email a@b.c; git config user.name relay
for i in 1 2 3 4; do git add -A; git commit -m "p ${GITHUB_RUN_ID}" || true; git pull --rebase --autostash || true; git push && break; sleep 4; done
