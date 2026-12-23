# Mounts, ConfigMaps and subPath

**Symptom:** a ConfigMap was updated, one Pod sees it and another never does.

## Mechanism

A volume is a mount in the container's mount namespace. A bind mount attaches
an existing directory or file at a second place, and holds on to **that inode**,
not the path used to reach it.

The kubelet updates a ConfigMap or Secret volume without ever leaving a file
half-written: it writes a new directory and renames one symlink over another.
A mount of the whole directory follows. A `subPath` mount holds the old file.

## Without Kubernetes

```sh
{{#include ../lab/mounts.sh}}
```

```text
{{#include ../lab/out/mounts.txt}}
```

<div class="vm-lab" data-lab="mounts"></div>

The directory mount shows the new value, so the update did happen. The `subPath`
mount still shows the old one, and `mountinfo` says why: it points at the file
in `..v1`, marked `//deleted`, which lives on only because it is mounted.

## In Kubernetes

```sh
{{#include ../k8s/configmap.sh}}
```

```text
{{#include ../k8s/out/configmap.txt}}
```

So there are three behaviours for one object: the directory follows after a
delay (from seconds to over a minute in runs of this script), `subPath` never does, and neither does an environment variable, which
was copied into the process when it started. None of them tells the
application: it must watch the file, or be restarted.

Watch the `..data` rename, not the file, if you use inotify.

## Diagnosing

`findmnt` or `/proc/<pid>/mountinfo` shows what is mounted where, from which
source. `//deleted` in `mountinfo` is a mount still holding a file that has been
removed.

Secret volumes are `tmpfs`, so they are not written to the node's disk; anyone
who can read the files in the container, or be root on the node, can still read
them.

## Change one thing

Replace the rename with a write into the old file,
`echo 'level=debug' >volume/..v1/app.conf`, and remove the lines that make and
delete the directories. Now both mounts show `debug`: the `subPath` mount holds
an inode, and this changes what is in that inode. The kubelet does not do this,
because a reader could then see half a file.

<link rel="stylesheet" href="demo/vendor/@xterm/xterm/xterm.css">
