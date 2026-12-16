#!/bin/bash
# Nginx chaos script (Ubuntu). Breaks your lab server in one random way.
#   Break it:    sudo bash chaos.sh
#   Restore it:  sudo bash chaos.sh reset
# Assumes: /etc/nginx/conf.d/mysite.conf and /var/www/mysite/index.html
# Tip: take a VM snapshot first. Don't read this file before you try to fix the fault.

CONF=/etc/nginx/conf.d/custom.conf
WEB=/var/www/mysite
IDX=$WEB/index.html
BK=/root/.chaos_backup
LOG=/root/.chaos_last

[ "$EUID" -eq 0 ] || { echo "Run with sudo."; exit 1; }
[ -f "$CONF" ] && [ -f "$IDX" ] || { echo "Lab files not found."; exit 1; }

reset() {
  [ -d "$BK" ] || { echo "No backup found. Use your VM snapshot."; return 1; }
  pkill -f "http.server 80" 2>/dev/null
  iptables -D INPUT -p tcp --dport 80 -j DROP 2>/dev/null
  cp "$BK/mysite.conf" "$CONF"
  read -r m o < "$BK/web.meta";  chmod "$m" "$WEB"; chown "$o" "$WEB"
  read -r m o < "$BK/idx.meta";  chmod "$m" "$IDX"; chown "$o" "$IDX"
  systemctl restart nginx
  echo "Restored. Check: curl localhost && curl localhost:82"
}

if [ "${1:-}" = "reset" ]; then reset; exit; fi

# Start from a clean state
if [ -d "$BK" ]; then reset >/dev/null 2>&1; else
  mkdir -p "$BK"
  cp "$CONF" "$BK/custom.conf"
  stat -c '%a %U:%G' "$WEB" > "$BK/web.meta"
  stat -c '%a %U:%G' "$IDX" > "$BK/idx.meta"
fi

f1() { echo "this_is_not_valid;" >> "$CONF"; systemctl restart nginx 2>/dev/null; }
f2() { systemctl stop nginx; }
f3() { chmod 000 "$IDX"; }
f4() { sed -i "s#root /var/www/mysite;#root /var/www/mysite_old;#" "$CONF"; systemctl reload nginx; }
f5() { systemctl stop nginx; nohup python3 -m http.server 80 --directory /tmp >/dev/null 2>&1 &
       sleep 1; systemctl start nginx 2>/dev/null; }
f6() { iptables -I INPUT -p tcp --dport 80 -j DROP; }
f7() { sed -i "s/listen 80/listen 8080/" "$CONF"; systemctl reload nginx; }
f8() { chmod 700 "$WEB"; }

n=$(( (RANDOM % 8) + 1 ))
"f$n" >/dev/null 2>&1
echo "$n" > "$LOG"; chmod 600 "$LOG"

echo "Something broke. Users say the site on port 80 is not working."
echo "Find the cause and fix it using only the terminal."
echo "When done (or stuck), open answer-key.md."

