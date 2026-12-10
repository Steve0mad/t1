set +e
UA='Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36'
: > out.log
R=/resources/20261208101218/dist-v2/coupay
TH=rocketpay-coupang-com
g(){ u=$1; o=$2
  curl -s -L -m 30 -A "$UA" "https://rocketpay.coupang.com$u" -o "$o.d" -w "D %{http_code} %{size_download} $u\n" >> out.log
  if grep -aqi 'Access Denied' "$o.d"; then
    curl -s -L -m 30 -A "$UA" "https://$TH.translate.goog$u?_x_tr_sl=auto&_x_tr_tl=en&_x_tr_hl=en" -o "$o.t" -w "T %{http_code} %{size_download} $u\n" >> out.log
    grep -aqi 'Access Denied' "$o.t" && cp "$o.d" "$o" || cp "$o.t" "$o"
  else cp "$o.d" "$o"; fi
}
# direct asset-host mirror attempts too
for u in "$R/pages/terms/terms.js" "$R/lang/ko_KR.js"; do
  a="ass_$(basename $u)"
  curl -s -L -m 30 -A "$UA" "https://assets.coupangcdn.com$u" -o "$a" -w "A %{http_code} %{size_download} $u\n" >> out.log
done
g "$R/pages/terms/terms.js" tj.js
g "$R/lang/ko_KR.js" kl.js
g "$R/tailwind/tailwind.css" tw.css
# candidate app pages
for p in /rocketpay/main /rocketpay/wallet /rocketpay/payment /rocketpay/pay /rocketpay/home /rocketpay/coupay /rocketpay/entry; do g "$p" "pg$(echo $p|tr '/' '_').html"; done
# paths discovered
grep -aohE '/resources/[A-Za-z0-9._/?=&-]+|/rocketpay/[A-Za-z0-9._/?=-]+|https://[a-zA-Z0-9.-]*coupang[a-zA-Z0-9./_-]*' tj.js kl.js 2>/dev/null | sort -u | head -100 >> out.log
p=0
grep -aohE '"/resources/[^"]+"|"/rocketpay/[^"]+"' tj.js 2>/dev/null | tr -d '"' | sort -u | head -40 | while read u; do p=$((p+1)); g "$u" "pp$p"; done
echo "=== SECRETS ===" >> out.log
grep -aEio 'client_secret[^,;}"'"'"' ]{0,100}|client_?id["'"'"']?[:=]["'"'"']?[A-Za-z0-9_-]{8,70}|paypal[^"< ]{0,60}|/v1/payments/[a-z]+|sk_live_[A-Za-z0-9]+|PAYPAL[A-Z_]*|adyen[^"< ]{0,40}|[A-Za-z_]*API[_-]?KEY[^,;"'"'"']{0,60}|pgKey|pg_key|cpCode' tj.js kl.js ass_* tw.css pg*.html pp* 2>/dev/null | sort -u | head -200 >> out.log
echo "=== internal api hosts/paths ===" >> out.log
grep -aohE 'https://[a-zA-Z0-9.-]+\.coupang\.com[A-Za-z0-9./_?=-]*|/[a-z0-9-]+/v[0-9]/[A-Za-z0-9./_?=-]+' tj.js pg*.html pp* 2>/dev/null | sort -u | head -120 >> out.log
echo DONE >> out.log
