. /lab/change.sh
# The first group may have 150 MiB rather than 64.
change memory 's|^echo 64M >$CG/app/memory.max$|echo 150M >$CG/app/memory.max|'
