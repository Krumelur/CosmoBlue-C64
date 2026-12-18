#!/bin/sh
# Talk to the C64 Ultimate via its REST API (Ultimate firmware 3.11+).
#   tools/c64u.sh run <file.prg>     reset, load and run
#   tools/c64u.sh crt <file.crt>     start a cartridge image (EasyFlash)
#   tools/c64u.sh reset
# Address: env C64U, else first line of C64/.c64u (e.g. 192.168.1.42).
# Optional network password: env C64U_PASSWORD.
set -e
cd "$(dirname "$0")/.."
HOST="${C64U:-$(head -n1 .c64u 2>/dev/null || true)}"
if [ -z "$HOST" ]; then
  echo "C64U address unknown: put the IP in C64/.c64u or call with C64U=<ip>" >&2
  exit 1
fi
PW_HDR=""
[ -n "$C64U_PASSWORD" ] && PW_HDR="X-Password: $C64U_PASSWORD"
# POST the file to a runner; $1 = runner (run_prg, run_crt), $2 = file
post() {
    code=$(curl -s -o /tmp/c64u.out -w '%{http_code}' --max-time 15 -X POST \
      ${PW_HDR:+-H "$PW_HDR"} -H "Content-Type: application/octet-stream" \
      --data-binary @"$2" "http://$HOST/v1/runners:$1")
    if [ "$code" != "200" ]; then
      # some firmware versions expect a multipart upload
      code=$(curl -s -o /tmp/c64u.out -w '%{http_code}' --max-time 15 -X POST \
        ${PW_HDR:+-H "$PW_HDR"} -F "file=@$2" "http://$HOST/v1/runners:$1")
    fi
    echo "C64U $HOST: HTTP $code"; cat /tmp/c64u.out; echo
    [ "$code" = "200" ]
}
case "$1" in
  crt) post run_crt "$2" ;;
  run) post run_prg "$2" ;;
  reset)
    curl -s --max-time 5 -X PUT ${PW_HDR:+-H "$PW_HDR"} "http://$HOST/v1/machine:reset"; echo ;;
  *) echo "usage: $0 run <prg> | crt <crt> | reset" >&2; exit 2 ;;
esac
