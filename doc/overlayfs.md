# Image layers and the writable layer

**Symptom:** changing a few bytes uses megabytes of disk. A deleted file does
not make the image smaller. Files vanish on restart.

## Mechanism

OverlayFS presents several directories as one. The image's layers are the
*lower* directories, read-only. Each container adds an *upper* one, where its
changes go. Changing a lower file first copies **the whole file** up. Deleting
one leaves a *whiteout* in the upper directory, and the original stays where it
was.

## Without Kubernetes

```sh
{{#include ../lab/overlayfs.sh}}
```

```text
{{#include ../lab/out/overlayfs.txt}}
```

<div class="vm-lab" data-lab="overlayfs"></div>

One byte changed, and `upper/big` is the size of the whole file: it was copied
up first. `upper/old` is a character device of size 0, the whiteout that hides
a file which `ls lower` still lists. So disk use follows the size of the files
touched, not of the changes, and a deletion frees nothing below.

## In Kubernetes

The writable layer belongs to the container, not to the Pod: a restart starts
from the image again. It lives on the node's disk and counts towards
ephemeral storage. Write data to a volume.

## Diagnosing

`findmnt -t overlay` on the node shows each container's lower and upper
directories. `du` on the upper directory is what the container has written.

## Change one thing

Delete a file in a later image layer: the image does not shrink, and the file
can still be read out of the earlier layer. That is why a secret removed by a
later build step is still published.

<link rel="stylesheet" href="demo/vendor/@xterm/xterm/xterm.css">
