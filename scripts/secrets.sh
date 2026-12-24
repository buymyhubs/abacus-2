#!/bin/bash
set -euo pipefail
dir=$1
pass_file=$dir/wifi_pass

die() { echo "$1" >&2; exit 1; }
ask() { IFS= read -rsp "$1: " "$2" || die "no password entered"; echo >&2; }

mkdir -p -m 700 "$dir"

if [ ! -s "$pass_file" ]; then
  ask "Password for Wi-Fi and SSH" pass
  bad='[|&\]'
  [[ ${#pass} -ge 8 && ${#pass} -le 63 && ! $pass =~ $bad ]] || die 'use 8 to 63 characters, without | & or \'
  ask "Same password again" again
  [ "$pass" = "$again" ] || die "passwords do not match"
  (umask 077; printf '%s\n' "$pass" > "$pass_file")
fi

for t in rsa ecdsa ed25519; do
  f=$dir/ssh_host_${t}_key
  [ -f "$f" ] || ssh-keygen -q -t "$t" -N '' -f "$f"
done
