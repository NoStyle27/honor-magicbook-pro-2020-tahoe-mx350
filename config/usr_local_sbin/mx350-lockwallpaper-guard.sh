#!/bin/sh
# MX350: macOS 26 login-window snapshot can be 3840x2160; NVMTL's Lanczos translation
# fails (imageblock cell coordinate not linear) and the lock screen is posterised/off-colour.
# Downscale the snapshot to the panel's 1920x1080 so the lock screen stays a 1:1 blit.
LOG=/var/log/mx350-lockwallpaper-guard.log
for f in /var/db/Wallpapers/*/Wallpaper.png; do
  [ -f "$f" ] || continue
  w=$(/usr/bin/sips -g pixelWidth "$f" 2>/dev/null | awk '/pixelWidth/{print $2}')
  h=$(/usr/bin/sips -g pixelHeight "$f" 2>/dev/null | awk '/pixelHeight/{print $2}')
  case "$w$h" in ''|*[!0-9]*) continue;; esac
  if [ "$w" -gt 1920 ] || [ "$h" -gt 1080 ]; then
    tmp="${f}.mx350-new"
    if /usr/bin/sips -z 1080 1920 "$f" --out "$tmp" >/dev/null 2>&1; then
      /usr/bin/chown root:wheel "$tmp" && /usr/bin/chmod 644 "$tmp" && /bin/mv -f "$tmp" "$f"
      echo "$(date '+%Y-%m-%d %H:%M:%S') resized $f ${w}x${h} -> 1920x1080" >> "$LOG"
    else
      /bin/rm -f "$tmp"
      echo "$(date '+%Y-%m-%d %H:%M:%S') sips failed for $f" >> "$LOG"
    fi
  fi
done
exit 0
