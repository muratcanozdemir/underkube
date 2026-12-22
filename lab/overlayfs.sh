mount -t tmpfs none /mnt
cd /mnt
mkdir lower upper work merged
echo 'from the image' >lower/config
echo 'delete me' >lower/old
dd if=/dev/zero of=lower/big bs=1M count=50 status=none
mount -t overlay overlay -o lowerdir=lower,upperdir=upper,workdir=work merged

echo "== before any write, the upper layer is empty =="
ls -A upper
echo "== change one byte of a 50 MiB file, edit one, delete one =="
printf 'x' | dd of=merged/big conv=notrunc status=none
echo 'changed' >>merged/config
rm merged/old
stat -c '%-24F %10s  %n' upper/*
echo "upper now holds $(du -sm upper | cut -f1) MiB"
echo "== the lower layer is untouched =="
cat lower/config; ls -1 lower
