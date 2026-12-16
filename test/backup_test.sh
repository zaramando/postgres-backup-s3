#!/bin/bash
# Runs backup.sh with fake pg_dump and aws binaries and checks what gets uploaded.
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
fail=0

run_case() {
  local name=$1 dump_exit=$2 want_exit=$3 want_upload=$4
  local dir; dir=$(mktemp -d)
  mkdir "$dir/bin"
  cat > "$dir/bin/pg_dump" <<STUB
#!/bin/bash
[ $dump_exit -eq 0 ] && echo "CREATE TABLE t();"
exit $dump_exit
STUB
  cat > "$dir/bin/aws" <<STUB
#!/bin/bash
cat > "$dir/uploaded"
STUB
  chmod +x "$dir/bin/"*
  (cd "$dir" && PATH="$dir/bin:$PATH" S3_ACCESS_KEY_ID=x S3_SECRET_ACCESS_KEY=x \
    S3_BUCKET=b S3_PREFIX=3 S3_ENDPOINT='**None**' POSTGRES_DATABASE=db \
    POSTGRES_HOST=h POSTGRES_PORT=5432 POSTGRES_USER=u POSTGRES_PASSWORD=p \
    bash "$ROOT/backup.sh" >/dev/null 2>&1)
  local got=$?
  local uploaded=no; [ -f "$dir/uploaded" ] && uploaded=yes
  if [ "$got" -ne "$want_exit" ] || [ "$uploaded" != "$want_upload" ]; then
    echo "FAIL $name: exit=$got (want $want_exit) uploaded=$uploaded (want $want_upload)"
    fail=1
  else
    echo "ok   $name"
  fi
  rm -rf "$dir"
}

run_case "successful dump is uploaded" 0 0 yes
run_case "failed dump is not uploaded" 1 3 no
exit $fail
