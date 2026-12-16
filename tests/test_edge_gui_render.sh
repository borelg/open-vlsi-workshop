#!/usr/bin/env bash
# Independent edge test: prove GUI tools actually RENDER pixels under Xvfb,
# not merely stay alive. Captures xwd of the root window and counts distinct
# colors; a blank/black screen would yield ~1 color. (tester-authored)
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
source tests/lib.sh

WORK=$(mktemp -d)
DISP=:96
XVFB_PID=""
APP_PID=""
cleanup() {
  [ -n "$APP_PID" ] && kill "$APP_PID" 2>/dev/null
  [ -n "$XVFB_PID" ] && kill "$XVFB_PID" 2>/dev/null
  wait 2>/dev/null
  rm -rf "$WORK"
}
trap cleanup EXIT

Xvfb "$DISP" -screen 0 1024x768x24 >"$WORK/xvfb.log" 2>&1 &
XVFB_PID=$!
sleep 2
DISPLAY="$DISP" xschem >"$WORK/xschem.log" 2>&1 &
APP_PID=$!
sleep 6

check "xschem still alive before capture" kill -0 "$APP_PID"
check "xwd capture succeeds" \
  bash -c "xwd -root -display '$DISP' -silent > '$WORK/cap.xwd' && [ -s '$WORK/cap.xwd' ]"

check "xschem window renders real content (>=50 distinct colors, >0.5% non-black)" \
  python3 - "$WORK/cap.xwd" <<'EOF'
import struct, sys, collections
data = open(sys.argv[1], 'rb').read()
h = struct.unpack('>25I', data[:100])
(header_size, _ver, _fmt, _depth, w, ht, _xoff, byte_order, _bu, _bbo,
 _bp, bpp, _bpl, _vc, rmask, gmask, bmask, _bprgb, _ce, ncolors,
 _ww, _wh, _wx, _wy, _wb) = h
off = header_size + ncolors * 12
pix = data[off:]
mask = rmask | gmask | bmask
fmt = '>I' if byte_order == 1 else '<I'
step = bpp // 8
cnt = collections.Counter()
for i in range(0, len(pix) - step + 1, step):
    cnt[struct.unpack_from(fmt, pix, i)[0] & mask] += 1
total = sum(cnt.values())
nonblack = total - cnt.get(0, 0)
print(f"capture: {w}x{ht}, distinct colors={len(cnt)}, non-black={nonblack}/{total}")
assert len(cnt) >= 50, f"only {len(cnt)} distinct colors - window likely blank"
assert nonblack / total > 0.005, "screen essentially all black - nothing rendered"
EOF

finish