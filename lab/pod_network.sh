. /lab/netns.sh
pod a 10.244.0.2
pod b 10.244.0.3
echo '== inside pod a =='
ip -n a -brief addr
ip -n a route
echo
echo '== on the node: one end of each veth pair, plugged into the bridge =='
ip -brief link show master cni0 | awk '{print $1, $2}'
echo
echo '== a to b =='
in_pod a ping -c 2 -q 10.244.0.3 | tail -3 | head -2
echo
echo '== pull the node end of b down =='
ip link set v-b down
in_pod a ping -c 2 -q -W 1 10.244.0.3 | grep transmitted
