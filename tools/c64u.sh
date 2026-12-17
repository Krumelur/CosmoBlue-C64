#!/bin/sh
# Talk to the C64 Ultimate via its REST API (Ultimate firmware 3.11+).
#   tools/c64u.sh run <file.prg>     reset, load and run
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
case "$1" in
  run)
    code=$(curl -s -o /tmp/c64u.out -w '%{http_code}' --max-time 10 -X POST \
      ${PW_HDR:+-H "$PW_HDR"} -H "Content-Type: application/octet-stream" \
      --data-binary @"$2" "http://$HOST/v1/runners:run_prg")
    if [ "$code" != "200" ]; then
      # some firmware versions expect a multipart upload
      code=$(curl -s -o /tmp/c64u.out -w '%{http_code}' --max-time 10 -X POST \
        ${PW_HDR:+-H "$PW_HDR"} -F "file=@$2" "http://$HOST/v1/runners:run_prg")
    fi
    echo "C64U $HOST: HTTP $code"; cat /tmp/c64u.out; echo
    [ "$code" = "200" ] ;;
  reset)
    curl -s --max-time 5 -X PUT ${PW_HDR:+-H "$PW_HDR"} "http://$HOST/v1/machine:reset"; echo ;;
  *) echo "usage: $0 run <prg> | reset" >&2; exit 2 ;;
esac
