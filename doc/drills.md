# Broken machines

Each of these starts a machine that is already broken. You get a symptom and a
shell. Find the cause, repair it, and type `check`, which tests the machine and
not what you typed. The cause is always more than one step from the symptom.

On your own machine, after `make image`, run `lab/run.sh drill_memory`. The
scripts in `lab/` hold the answers, so leave them until you are done.

## A worker that is killed

A worker needs less memory than its limit allows, and is OOM-killed all the
same.

<div class="vm-lab" data-lab="drill_memory"></div>

<details>
<summary>A hint</summary>

A limit is on the whole [cgroup](memory.md), not on one program. What else is
charged to it?

</details>

<details>
<summary>One way through it</summary>

```text
{{#include ../lab/out/drill_memory.solved.txt}}
```

Files in `tmpfs` are memory, charged to the group that wrote them. They piled
up because the cleaner no longer matched their names, which nothing reported.

</details>

## A full filesystem with nothing in it

A filesystem is full, and the files on it do not add up.

<div class="vm-lab" data-lab="drill_disk"></div>

<details>
<summary>A hint</summary>

[A full disk](disk_full.md) has a case where `du` and `df` disagree.

</details>

<details>
<summary>One way through it</summary>

```text
{{#include ../lab/out/drill_disk.solved.txt}}
```

Removing a file frees nothing while a process still has it open. The rotation
worked for the name and not for the space, until the writer was told.

</details>

## A server that does not answer

A server is running and uses no CPU, and calls to it time out.

<div class="vm-lab" data-lab="drill_timeout"></div>

<details>
<summary>A hint</summary>

Look at its [queue](tcp.md), then at what the process is waiting for:
`/proc/<pid>/wchan`, or `/proc/<pid>/stack`.

</details>

<details>
<summary>One way through it</summary>

```text
{{#include ../lab/out/drill_timeout.solved.txt}}
```

A pipe holds only so much. With its reader stopped, the server's `write` to
the log waited, so it accepted nothing, and the queue of connections filled.

</details>

<link rel="stylesheet" href="demo/vendor/@xterm/xterm/xterm.css">
