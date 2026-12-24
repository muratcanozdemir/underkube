# Runs inside a 32-bit Debian container: install what the machine needs, add our
# own files, and pack it. A 32-bit one, because the emulator is a 32-bit PC.
set -eu
# No initrd of the package's own: pack.sh makes one.
echo 'do_initrd = no' >/etc/kernel-img.conf
apt-get update
apt-get install -y --no-install-recommends linux-image-686 kmod \
	python3 iproute2 nftables iputils-ping procps util-linux e2fsprogs \
	libcap2-bin conntrack openssl uidmap libbpf1 bpftool cpio zstd nginx haproxy
cp /in/init /init
cp /in/lab.sh /usr/local/bin/lab
chmod +x /init /usr/local/bin/lab
cp -r /in/lab /lab
cp -r /in/bpf /bpf
cp /in/modules /modules
sh /in/pack.sh
chown "$OWNER" /out/*
