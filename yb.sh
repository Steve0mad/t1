#!/bin/bash
exec > out.log 2>&1
set -u
B=https://yanobeauty.myshopify.com
UA='Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Safari/537.36'
curl -sS -m 30 -A "$UA" -D h_root.txt "$B/" -o root.html -w 'root HTTP=%{http_code} size=%{size_download}\n'
for p in robots.txt sitemap.xml cart.js meta.json products.json; do
  fn=$(echo "$p" | tr '/?=&' '____')
  curl -sS -m 30 -A "$UA" "$B/$p" -o "p_$fn" -w "$p HTTP=%{http_code} size=%{size_download}\n"
done
echo "== robots =="; cat p_robots.txt 2>/dev/null | head -40
grep -oE 'https://[^"'"'"' ]+\.js[^"'"'"' <]*' root.html | sort -u > assets.txt
grep -oE '"[^"]*\.js[^"]*"' root.html | tr -d '"' | sort -u >> assets.txt
sort -u assets.txt -o assets.txt
echo "== assets =="; wc -l assets.txt; head -40 assets.txt
i=0
while read -r a; do
  i=$((i+1)); [ $i -gt 60 ] && break
  case "$a" in http*) u="$a";; /*) u="$B$a";; *) u="$B/$a";; esac
  curl -sS -m 30 -A "$UA" "$u" -o "a_$i.js" -w "asset HTTP=%{http_code} size=%{size_download}\n"
done < assets.txt
echo "=== GREP ==="
grep -aoiE 'paypal[^"'"'"'<]{0,80}|client_id["'"'"':= ]+[A-Za-z0-9_-]{10,}|client_secret["'"'"':= ]+[A-Za-z0-9_-]{10,}|pk_live_[A-Za-z0-9]+|sk_live_[A-Za-z0-9]+|merchant[_-]?id["'"'"':= ]+[A-Za-z0-9_-]{4,}|paypal\.com/sdk[^"'"'"' <]*' root.html a_*.js p_*.txt p_*.xml p_*.json 2>/dev/null | sort -u | head -120
echo "=== meta ==="; grep -aoiE '"name":"[^"]*"|"currency":"[^"]*"|"country":"[^"]*"|"shop_id":[0-9]+|"id":[0-9]+' p_meta.json 2>/dev/null | head
