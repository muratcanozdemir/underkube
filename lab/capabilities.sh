echo '== root with every capability =='
ip link add d0 type dummy && echo 'created an interface' && ip link del d0

echo
echo '== still uid 0, without CAP_NET_ADMIN =='
capsh --drop=cap_net_admin -- -c 'id -u; ip link add d0 type dummy' 2>&1

echo
echo '== an ordinary user =='
setpriv --reuid=1000 --regid=1000 --clear-groups sh -c '
	id
	grep -E "^Cap(Eff|Bnd)" /proc/self/status'

echo
echo '== a user namespace: root inside, nobody special outside =='
# Container uids 0-65535 become host uids 100000-165535, which is how a Pod
# with hostUsers: false is set up.
unshare --user --map-users=100000,0,65536 --map-groups=100000,0,65536 \
	--setuid 0 --setgid 0 sh -c 'echo "inside: uid $(id -u)"; cat /proc/self/uid_map; exec sleep 2' &
sleep 1
echo "outside, the same process runs as uid $(ps -o uid= -p $! | tr -d ' ')"
wait
