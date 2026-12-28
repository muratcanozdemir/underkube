cd /tmp
# Elliptic-curve keys, chosen for speed alone: they are quick to make on the slow
# emulated PC in the browser, where RSA keys took long. It is not a claim that
# they protect better, and nothing shown here depends on the kind of key.
ec='-newkey ec -pkeyopt ec_paramgen_curve:prime256v1'
openssl req -x509 $ec -nodes -days 1 -subj '/CN=lab ca' -keyout ca.key -out ca.crt 2>/dev/null
openssl req $ec -nodes -subj '/CN=web' -keyout web.key -out web.csr 2>/dev/null
echo 'subjectAltName=DNS:web.default.svc' >san
openssl x509 -req -in web.csr -CA ca.crt -CAkey ca.key -CAcreateserial -days 1 -extfile san -out web.crt 2>/dev/null
check() { echo "\$ openssl verify $*"; openssl verify "$@" web.crt 2>&1 | grep -E 'error [0-9]+|OK$'; }
check -CAfile ca.crt -verify_hostname web.default.svc
check -CAfile ca.crt -verify_hostname web
check -verify_hostname web.default.svc
check -CAfile ca.crt -attime $(($(date +%s) + 172800))
