# Two real proxies in front of the same four backends, and what each calls every
# way of failing.
d=$(mktemp -d)
ip link set lo up

# 9001 answers, 9002 has nothing listening, 9003 hangs up without answering,
# 9004 takes the request and says nothing.
python3 -c '
import socket, threading
def serve(port, then):
    s = socket.create_server(("127.0.0.1", port))
    held = []
    while True:
        c, _ = s.accept(); c.recv(1000)
        if then == "answer": c.sendall(b"HTTP/1.1 200 OK\r\nContent-Length: 0\r\nConnection: close\r\n\r\n")
        if then == "keep": held.append(c)
        else: c.close()
for port, then in ((9001, "answer"), (9003, "close")):
    threading.Thread(target=serve, args=(port, then)).start()
serve(9004, "keep")' &
backends=$!

cat >$d/nginx.conf <<CONF
daemon off; master_process off; pid $d/nginx.pid; error_log $d/nginx.log error;
events {}
http {
  access_log off;
  client_body_temp_path $d; proxy_temp_path $d; fastcgi_temp_path $d; uwsgi_temp_path $d; scgi_temp_path $d;
  proxy_connect_timeout 1s; proxy_read_timeout 1s; proxy_next_upstream off;
  upstream none { server 127.0.0.1:9001 down; }
  server {
    listen 127.0.0.1:8001;
    location /answers  { proxy_pass http://127.0.0.1:9001; }
    location /refuses  { proxy_pass http://127.0.0.1:9002; }
    location /hangs-up { proxy_pass http://127.0.0.1:9003; }
    location /silent   { proxy_pass http://127.0.0.1:9004; }
    location /nobody   { proxy_pass http://none; }
  }
}
CONF

{
	cat <<CONF
global
  log stdout format raw local0
defaults
  mode http
  log global
  log-format "%b %ST %ts"
  timeout client 5s
  timeout connect 1s
  timeout server 1s
  retries 0
frontend front
  bind 127.0.0.1:8002
CONF
	for b in answers refuses hangs-up silent nobody; do echo "  use_backend $b if { path /$b }"; done
	port=9001
	for b in answers refuses hangs-up silent; do
		printf 'backend %s\n  server s 127.0.0.1:%s\n' $b $port
		port=$((port + 1))
	done
	echo 'backend nobody'
} >$d/haproxy.cfg

nginx -e $d/nginx.log -c $d/nginx.conf &
nginx=$!
haproxy -f $d/haproxy.cfg >$d/haproxy.log 2>&1 &
haproxy=$!
for port in 8001 8002 9001 9003 9004; do until ss -Hltn | grep -q ":$port "; do sleep 0.2; done; done

status() {
	python3 -c 'import http.client, sys
c = http.client.HTTPConnection("127.0.0.1", int(sys.argv[1]), timeout=30)
c.request("GET", "/" + sys.argv[2]); print(c.getresponse().status, end="")' $1 $2
}

echo '== the status each proxy sends =='
printf '%-10s %-6s %s\n' backend nginx haproxy
for b in answers refuses hangs-up silent nobody; do
	printf '%-10s %-6s %s\n' $b "$(status 8001 $b)" "$(status 8002 $b)"
done
sleep 1

echo
echo '== what nginx wrote down =='
sed -E 's/.*\[error\] [^ ]+ \*[0-9]+ //; s/, client: .*request: "GET (\/[a-z-]+).*/  \1/' $d/nginx.log

echo
echo '== what haproxy wrote down: backend, status, how the session ended =='
grep -E '^(answers|refuses|hangs-up|silent|nobody) ' $d/haproxy.log

kill $nginx $haproxy $backends
rm -rf $d
