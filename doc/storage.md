# Volumes, durability and remote filesystems

**Symptom:** data was lost after a node failure although the Pod used a volume.
Or a process hangs and cannot be killed.

## What a claim is

A PersistentVolumeClaim is not a disk. It is a request, bound to a
PersistentVolume, which may be a block device, a directory on one node, an NFS
export or something else. A CSI driver does the provisioning, *attaching* (a
device to a node) and *mounting* (a filesystem to a directory). The two fail
separately:

| Event | The step | Look at |
|---|---|---|
| `FailedAttachVolume` | the storage system would not give the node the device | driver's controller logs; is it still attached elsewhere? |
| `FailedMount` | the node could not mount it | node's kernel log; filesystem, permissions, mount helper |

## Persistent is not durable

| Volume | Survives a container restart | Pod deletion | Node loss |
|---|---|---|---|
| writable layer | no | no | no |
| `emptyDir` | yes | no | no |
| `local` or `hostPath` | yes | yes | no |
| network or replicated block storage | yes | yes | depends on the system |

No volume type makes a `write` durable by itself. Data is in the page cache
until `fsync` returns, and a new file's *name* is durable only after its
directory is synced too.

```python
import os
import tempfile

with tempfile.TemporaryDirectory() as directory:
    temporary, final = os.path.join(directory, "new"), os.path.join(directory, "state")
    with open(temporary, "w") as f:
        f.write("complete")
        f.flush()
        os.fsync(f.fileno())          # the contents
    os.rename(temporary, final)       # readers see the old file or the new one
    fd = os.open(directory, os.O_RDONLY)
    os.fsync(fd)                      # the name
    os.close(fd)
    with open(final) as f:
        assert f.read() == "complete"
```

## When a filesystem stops answering

A read or write on a hard-mounted NFS volume whose server is gone does not
fail; it waits. The process shows as state `D` in `ps`. NFS waits can usually be
ended by `SIGKILL`, but not by gentler signals, and some paths and drivers
cannot be interrupted at all; then the Pod stays `Terminating`. `soft` mounts
return errors instead, at the risk of silently incomplete writes.

## Without Kubernetes

A frozen filesystem makes writers wait in the same state, and needs no server.
`fsfreeze` is what a snapshot tool uses to hold a filesystem still:

```sh
{{#include ../lab/frozen.sh}}
```

```text
{{#include ../lab/out/frozen.txt}}
```

<div class="vm-lab" data-lab="frozen"></div>

The writer is in state `D` inside the kernel, before the file was even made.
`SIGKILL` is recorded as pending (`0x100` in `SigPnd` is the bit for signal 9) and nothing acts
on it, because this wait does not look for signals. Only when the filesystem
thaws does the kernel finish what the writer was doing and then end it: the file
now exists, empty. So a `kill -9` that "does nothing" points at what the
process is waiting for, not at the process.

This reproduces a filesystem that has stopped, not NFS: which signals a wait
there answers to is up to that filesystem.

## Diagnosing

```sh
ps -eo pid,stat,wchan:32,cmd | awk '$2 ~ /^D/'   # who is waiting, and in what
cat /proc/$PID/stack                             # the way it got there (root)
dmesg -T | grep -E 'blocked for more than|not responding|I/O error'
findmnt -T $DIRECTORY                            # which filesystem that path is on
```

In Kubernetes run these on the node, not in the Pod. `kubectl describe pod`
tells the two steps apart: `FailedAttachVolume` sends you to the driver's
controller logs, `FailedMount` to the node's kernel log.

## Change one thing

In the example, remove the `fsync` of the directory. It still passes, and it
would pass however often you ran it: the difference shows only if the machine
loses power before the directory reaches the disk. Durability cannot be tested
by reading back what you wrote.

<link rel="stylesheet" href="demo/vendor/@xterm/xterm/xterm.css">
