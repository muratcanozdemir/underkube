# Deletion: owners and finalizers

**Symptom:** an object, or a whole namespace, stays `Terminating` for ever.

## Mechanism

Two fields govern deletion. An **ownerReference** makes the garbage collector
delete dependants with their owner. A **finalizer** is a note that somebody has
cleanup to do: deleting then only sets `deletionTimestamp`, and the object goes
when the last finalizer is removed. A controller is expected to notice, clean
up and remove its note.

## In Kubernetes

```sh
{{#include ../k8s/finalizer.sh}}
```

```text
{{#include ../k8s/out/finalizer.txt}}
```

The first line says `deleted` and the object is still there: the reply only
means that the deletion was accepted. `deletionTimestamp` with a non-empty
`finalizers` list is the whole of `Terminating`, and the object was gone as soon
as the list was empty.

## Diagnosing

A stuck finalizer means its controller is not doing its part: it is not
running, lacks permission, or cannot reach the thing it must clean. Read
`metadata.finalizers` for its name, and that controller's logs.

Removing the finalizer by hand makes the object vanish and skips the cleanup:
the disk, load balancer or record it stood for may live on unowned.

A Pod stuck `Terminating` is usually different: its node's kubelet has not
confirmed that the containers stopped. The node may be gone, or a process may
be in [uninterruptible sleep](storage.md#when-a-filesystem-stops-answering).

## Change one thing

Give the object a second finalizer and remove only the first. The object stays,
`deletionTimestamp` and all: it goes when the list is empty, so each controller
can finish its own work without knowing about the others.
