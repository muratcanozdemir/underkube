# A full disk

**Symptom:** `No space left on device`, and `df` shows room.

## Mechanism

A filesystem runs out of two things independently: **blocks** for data and
**inodes** for files. Both report `ENOSPC`. A third case, a quota, reports
`EDQUOT`.

And a file's space is freed when the last *name* and the last *open
descriptor* are gone. Removing a log that a process still writes frees nothing.

## Without Kubernetes

```sh
{{#include ../lab/disk_full.sh}}
```

```text
{{#include ../lab/out/disk_full.txt}}
```

<div class="vm-lab" data-lab="disk_full"></div>

In the first case `df` shows no bytes used and every inode used, so `df -h`
alone would have cleared the disk of blame. In the second, `du` finds nothing
while the filesystem still counts the space: the link ending in `(deleted)`
names the file, and only closing it gave the space back.

## In Kubernetes

Volumes, logs, images and writable layers often share the node's one
filesystem, so one Pod's files can put the whole node into
[`DiskPressure`](eviction.md).

## Diagnosing

```sh
df -h; df -i                       # bytes, then inodes
find /proc/*/fd -ls 2>/dev/null | grep '(deleted)'
du -xsh /var/log/pods/* /var/lib/containerd/* 2>/dev/null
```

`du` walks names; `df` asks the filesystem. A large difference between them
means unnamed files that are still open, or files hidden under a mount. Restart
the process, or truncate the file through `/proc/<pid>/fd/<n>`.

## Change one thing

Mount with `nr_inodes=200` instead of 100. The failure moves to file number 200,
and `df -h` still shows nothing used: the size of the filesystem had no part in
it.

<link rel="stylesheet" href="demo/vendor/@xterm/xterm/xterm.css">
