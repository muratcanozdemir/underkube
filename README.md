# underkube

Kubernetes from the Linux kernel upwards: a book of experiments.

**Read the book:** <https://muratcanozdemir.github.io/underkube/>

Each chapter follows one chain: symptom, Kubernetes abstraction, Linux or
distributed-systems primitive, observable evidence, failure mode. The output in
the book was printed by the scripts beside it.

| Directory | What is in it |
|---|---|
| `doc/` | the book |
| `lab/` | Linux experiments, without Kubernetes, and their output; eBPF programs in `lab/bpf/` |
| `k8s/` | the same things in a `kind` cluster, and their output |
| `src/` | Python models: scheduler, watches, leases, retries and others |
| `tests/` | tests of the models and of the book |

```sh
make test       # Python 3.10 or newer, nothing else
make site       # the book with its demos: mdBook, Docker, Node 22.15+
make book       # preview it
make cluster    # needs Docker, kind and kubectl
make help
```

The book's Python examples marked "Try it" run in the browser (Pyodide), and
the Linux experiments run there too, in an emulated PC (v86). Both are static
files, so GitHub Pages can serve them. `make site` downloads and builds them;
none is committed.

The Linux experiments run in **privileged** containers. Read
[Running the experiments](doc/running.md) first.

## License

The code is [MIT](LICENSE). The text of the book, in `doc/`, is
[CC BY 4.0](LICENSE-docs); the code examples in it are MIT too. The software
that the demos download and run keeps its own licences, listed in
[doc/licenses.md](doc/licenses.md).
