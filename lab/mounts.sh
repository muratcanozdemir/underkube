mount -t tmpfs none /mnt
cd /mnt
# How the kubelet lays out a ConfigMap volume: the visible name is a link
# through ..data, and an update swaps ..data with one atomic rename.
mkdir volume volume/..v1
echo 'level=info' >volume/..v1/app.conf
ln -s ..v1 volume/..data
ln -s ..data/app.conf volume/app.conf

mkdir whole; touch single
mount --bind volume whole
mount --bind "$(readlink -f volume/app.conf)" single   # what subPath does
echo "before:  directory mount: $(cat whole/app.conf)   subPath mount: $(cat single)"

mkdir volume/..v2
echo 'level=debug' >volume/..v2/app.conf
ln -s ..v2 volume/..tmp && mv -T volume/..tmp volume/..data
rm -r volume/..v1
echo "after:   directory mount: $(cat whole/app.conf)  subPath mount: $(cat single)"
grep single /proc/self/mountinfo | awk '{print "the subPath mount now points at:", $4}'
