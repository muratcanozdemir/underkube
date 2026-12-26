# A program built for another machine. The kernel reads the start of the file,
# finds nothing that can run it, and execve fails with ENOEXEC.
cp /bin/true /tmp/foreign
# Bytes 18 and 19 of an ELF file name the machine it was built for: 3 is 32-bit
# x86, 62 is x86-64, 183 is AArch64. Claim another one and change nothing else.
machine() { od -An -tu2 -j18 -N2 "$1" | tr -d ' '; }
other='\267' # 183
[ "$(machine /bin/true)" != 183 ] || other='\076' # 62
printf "$other" | dd of=/tmp/foreign bs=1 seek=18 conv=notrunc status=none

echo "uname -m: $(uname -m)"
echo "/bin/true is built for machine $(machine /bin/true)"
echo "/tmp/foreign is built for machine $(machine /tmp/foreign)"
python3 -c '
import os
try:
    os.execv("/tmp/foreign", ["foreign"])
except OSError as e:
    print(f"execve: errno {e.errno}, {e.strerror}")
'
# A shell reports the same refusal as "could not be executed".
sh -c /tmp/foreign || echo "exit status $?"
