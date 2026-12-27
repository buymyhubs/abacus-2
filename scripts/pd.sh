#!/bin/bash
PATCH="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../pd" && pwd)/abacus2.pd"
INTERFACE=${ABACUS_INTERFACE:-UMC404HD 192k}
CONTROLLER=${ABACUS_CONTROLLER:-ABACUS 2.decimal}
RECORDINGS=${ABACUS_RECORDINGS:-$(dirname -- "$(dirname -- "$PATCH")")/recordings}
ARGS=(-nogui -noprefs -r 44100 -inchannels 4 -outchannels 4 -rt -audiobuf 20
  -send "rec-prefix symbol $RECORDINGS/abacus2-$(date +%Y%m%d-%H%M%S)-$RANDOM")

# pd only picks the right device by its number, so look the number up in $list
number() {
  awk -v want="$1" -v section="audio $2 devices:" '
    /devices:$/ { found = ($0 == section); next }
    found { name = $0; sub(/^[0-9]+\. /, "", name); if (name == want) { print $1 + 0; exit } }
  ' <<<"$list"
}

if [ "$(uname)" = Darwin ]; then
  PD=${PD:-$(command -v pd || ls -d /Applications/Pd*.app/Contents/Resources/bin/pd | tail -1)}
  list=$("$PD" -nogui -noprefs -stderr -noaudio -listdev -send "pd quit" 2>&1)
  input=$(number "Core Audio: $INTERFACE" input)
  output=$(number "Core Audio: $INTERFACE" output)
  [ -n "$input" ] && [ -n "$output" ] || echo "pd.sh: '$INTERFACE' not found, using the default audio device" >&2
  exec "$PD" "${ARGS[@]}" \
    ${input:+-audioindev "$input"} ${output:+-audiooutdev "$output"} \
    -midiaddindev "$INTERFACE" -midiaddindev "$CONTROLLER" \
    -midiaddoutdev "$INTERFACE" -midiaddoutdev "$CONTROLLER" \
    "$PATCH"
fi

for _ in $(seq 60); do
  card=$(grep -F -- "- $INTERFACE" /proc/asound/cards | awk '{print $1; exit}')
  [ -n "$card" ] && break
  sleep 0.5
done
[ -n "$card" ] || echo "pd.sh: no sound card named '$INTERFACE', using card 0" >&2
device=plughw:${card:-0}
list=$(pd -nogui -noprefs -stderr -noaudio -alsa -alsaadd "$device" -listdev -send "pd quit" 2>&1)
input=$(number "$device" input)
output=$(number "$device" output)

# keeps reconnecting, so a replugged device comes back; ends when pd does
while kill -0 $$ 2>/dev/null; do
  aconnect "$INTERFACE:0" "Pure Data:0"
  aconnect "$CONTROLLER:0" "Pure Data:1"
  aconnect "Pure Data:2" "$INTERFACE:0"
  aconnect "Pure Data:3" "$CONTROLLER:0"
  sleep 2
done >/dev/null 2>&1 &

LOG=$(dirname -- "$RECORDINGS")/pd.log
{
  date
  cat /proc/asound/cards
  cat "/proc/asound/card${card:-0}"/stream*
  echo "pd uses $device (input number ${input:-missing}, output number ${output:-missing})"
} >"$LOG" 2>&1
(sleep 10; cat "/proc/asound/card${card:-0}"/stream*) >>"$LOG" 2>&1 &

exec pd -stderr "${ARGS[@]}" -alsa -alsaadd "$device" \
  ${input:+-audioindev "$input"} ${output:+-audiooutdev "$output"} \
  -alsamidi -midiindev 1,2 -midioutdev 1,2 "$PATCH" >>"$LOG" 2>&1
