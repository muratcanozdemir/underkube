# Licences

| What | Licence |
|---|---|
| The code: models, experiments, tools, and the examples in these pages | [MIT](https://github.com/muratcanozdemir/underkube/blob/main/LICENSE) |
| The text of this book | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |

© 2026 Murat Can Ozdemir.

## Software served with the demos

The in-browser demos run other people's software, each under its own licence.

| What | Licence | Source |
|---|---|---|
| [Pyodide](https://pyodide.org/), with CPython | MPL 2.0, PSF | [pyodide/pyodide](https://github.com/pyodide/pyodide) |
| [v86](https://github.com/copy/v86), the PC emulator | BSD 2-Clause ([text](demo/vendor/v86/LICENSE)) | [copy/v86](https://github.com/copy/v86) |
| [xterm.js](https://xtermjs.org/), the terminal | MIT ([text](demo/vendor/@xterm/xterm/LICENSE)) | [xtermjs/xterm.js](https://github.com/xtermjs/xterm.js) |
| SeaBIOS and the VGA BIOS | LGPL 3 ([text](demo/vendor/bios/COPYING.LESSER)) | [SeaBIOS](https://www.seabios.org/) |
| Debian 12: the Linux kernel and the tools in the machine | GPL, LGPL and others | [each package's source](demo/vm/sources.txt) |

Each Debian package's copyright file is inside the machine, under
`/usr/share/doc`. The programs are unmodified Debian builds. The list of sources
is written when the machine is built, and points at
[snapshot.debian.org](https://snapshot.debian.org/), which keeps every version
Debian has published. If you cannot get a source from there, open an issue and
it will be provided.
