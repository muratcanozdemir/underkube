#!/bin/sh
# Download what the demos run on, check it, and put it where mdBook will copy it
# from. Nothing here is committed. Usage: tools/fetch.sh
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
vendor=$root/doc/demo/vendor
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# npm NAME VERSION SHA512 FILE...: take those files from a published package.
npm_files() {
	name=$1 version=$2 digest=$3
	shift 3
	mkdir -p "$work/$name" "$vendor/$name"
	curl -sSfL -o "$work/$name.tgz" "https://registry.npmjs.org/$name/-/${name##*/}-$version.tgz"
	[ "$(openssl dgst -sha512 -binary "$work/$name.tgz" | openssl base64 -A)" = "$digest" ] ||
		{ echo "$name $version: checksum mismatch" >&2; exit 1; }
	tar -xzf "$work/$name.tgz" -C "$work/$name"
	for file; do cp "$work/$name/package/$file" "$vendor/$name/"; done
}

npm_files pyodide 314.0.8 '74Wq1kXOC+CCEzAfxuRAO701nAcCMLjf8NrwvWpu8S41dVMXwXmLQ05dYB+F4e46AdnGo0oq7YHSVUpHsoarLQ==' \
	pyodide.mjs pyodide.asm.mjs pyodide.asm.wasm python_stdlib.zip pyodide-lock.json

# The models are copied, not rewritten, so a demo runs the code that is tested.
mkdir -p "$root/doc/demo/py"
cp "$root"/src/*.py "$root/doc/demo/py/"

# The emulator, its terminal, and the BIOS that it boots with.
npm_files v86 0.5.494 'ADC7I/RMC7u/FSgYv8d68I3DkL2+drxalZsjMXKqJ/XIbM62KvHvk4mFAjavloQSH0svkFY72EUzg5RM34BQug==' \
	build/libv86.mjs build/v86.wasm LICENSE
npm_files @xterm/xterm 6.0.0 'TQwDdQGtwwDt+2cgKDLn0IRaSxYu1tSUjgKarSDkUM0ZNiSRXFpjxEsvc/Zgc5kq5omJ+V0a8/kIM2WD3sMOYg==' \
	lib/xterm.mjs css/xterm.css LICENSE

commit=3d290f2fcdde31e41a70374fc87fc6ba19bc6849
mkdir -p "$vendor/bios"
for pair in seabios.bin:73e3f359102e3a9982c35fce98eb7cd08f18303ac7f1ba6ebfbe6cdc1c244d98 \
	vgabios.bin:a4bc0d80cc3ca028c73dafa8fee396b8d054ce87ebd8abfbd31b06b437607880 \
	COPYING.LESSER:a853c2ffec17057872340eee242ae4d96cbf2b520ae27d903e1b2fef1a5f9d1c; do
	file=${pair%:*}
	curl -sSfL -o "$vendor/bios/$file" "https://raw.githubusercontent.com/copy/v86/$commit/bios/$file"
	echo "${pair#*:}  $vendor/bios/$file" | sha256sum -c --quiet
done
