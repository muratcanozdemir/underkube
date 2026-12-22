# Runs inside the image: keep the modules that are asked for and what they need,
# drop what a lab never reads, and write out the kernel and the initramfs.
set -eu
version=$(ls /lib/modules)
mkdir -p /out /keep
for m in $(cat /modules); do
	modprobe -S "$version" --show-depends "$m" | awk '$1 == "insmod" {print $2}'
done | sort -u >/keep/list
for f in $(cat /keep/list); do mkdir -p "/keep$(dirname "$f")"; cp "$f" "/keep$f"; done
cp /lib/modules/"$version"/modules.order /lib/modules/"$version"/modules.builtin* "/keep/lib/modules/$version/"
cp /boot/vmlinuz-"$version" /out/vmlinuz
rm -rf /lib/modules/"$version"
mkdir -p /lib/modules && cp -a "/keep/lib/modules/$version" /lib/modules/
depmod "$version"
# What the image is made of, and where each package's source is kept. Built-Using
# names the source of a binary that was made from another package's.
{
	echo "Debian packages in the machine, with the source of each:"
	echo
	dpkg-query -W -f '${source:Package} ${source:Version}\n${Built-Using}\n' |
		tr ',' '\n' | sed -E 's/[()=]/ /g' | awk 'NF == 2 {print $1, $2}' | sort -u |
		while read -r name ver; do
			echo "$name $ver  https://snapshot.debian.org/package/$name/$ver/"
		done
} >/out/sources.txt
# The copyright files stay: their licences ask to travel with the programs.
find /usr/share/doc -type f ! -name copyright -delete
rm -rf /keep /boot/* /usr/share/man /usr/share/locale /usr/share/info \
	/var/cache/apt /var/lib/apt /var/lib/dpkg /usr/lib/udev/hwdb* /usr/bin/perl* /usr/lib/i386-linux-gnu/perl* /usr/share/perl* \
	/usr/bin/apt* /usr/lib/apt /usr/lib/i386-linux-gnu/libapt* /usr/bin/dpkg* /usr/share/zoneinfo /usr/share/bug /usr/share/lintian
cd /
# Docker mounts its own resolv.conf, hosts and hostname over the container's, and
# they describe the machine that builds. The lab writes its own at boot.
find . -xdev \( -path ./out -o -path ./in -o -path ./proc -o -path ./sys -o -path ./dev -o -path ./.dockerenv \
	-o -path ./etc/resolv.conf -o -path ./etc/hosts -o -path ./etc/hostname \) -prune -o -print |
	cpio -o -H newc --quiet | zstd -15 -q -o /out/initramfs
