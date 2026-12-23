# A filesystem that stops answering: ext4 on a loop device, frozen, so that a
# write has to wait. A hung NFS or cloud volume looks the same from outside.
dd if=/dev/zero of=/var/tmp/frozen.img bs=1M count=16 status=none
mkfs.ext4 -q /var/tmp/frozen.img
mkdir -p /mnt/frozen
mount -o loop /var/tmp/frozen.img /mnt/frozen
# Thaw whatever happens: a filesystem left frozen holds its writers, and the
# loop device, until it is thawed.
trap 'fsfreeze -u /mnt/frozen 2>/dev/null; umount /mnt/frozen; rm -f /var/tmp/frozen.img' EXIT

echo '== freeze the filesystem, then write to it =='
fsfreeze -f /mnt/frozen
sh -c 'echo hello >/mnt/frozen/file; echo "the write returned"' &
writer=$!
sleep 1
grep '^State' /proc/$writer/status
echo "waiting in: $(grep -o -m1 'mnt_want_write' /proc/$writer/stack)"

echo
echo '== SIGKILL does not end it: the signal waits too =='
kill -KILL $writer
sleep 1
grep -E '^(State|SigPnd)' /proc/$writer/status

echo
echo '== thaw, and the signal is delivered =='
fsfreeze -u /mnt/frozen
wait $writer
echo "exit status $?"
echo "bytes in the file: $(stat -c %s /mnt/frozen/file)"
