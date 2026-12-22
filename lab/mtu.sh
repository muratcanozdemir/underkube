. /lab/netns.sh
pod a 10.244.0.2
pod b 10.244.0.3
# A smaller MTU on b's link, as an overlay or a VPN leaves one somewhere.
ip link set v-b mtu 1400
ip -n b link set eth0 mtu 1400

echo '== small and large pings, fragmentation forbidden =='
for size in 1000 1372 1400 1472; do
	if in_pod a ping -M do -c 1 -W 1 -s $size 10.244.0.3 >/dev/null 2>&1
	then echo "payload $size: passes"; else echo "payload $size: lost"; fi
done
echo "(payload + 8 bytes of ICMP + 20 of IP = packet size)"
