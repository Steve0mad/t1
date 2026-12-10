#!/usr/bin/env bash
mkdir -p out
exec > >(tee out.log) 2>&1
echo "start $(date -u) ip=$(curl -sS -m 10 https://api.ipify.org)"
UA='Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36'
g(){ lbl=$1; url=$2; ref=$3
  fn="out/$(echo "$lbl" | tr '/.:?=&' '_________')"
  if [ -n "$ref" ]; then RH=(-H "Referer: $ref"); else RH=(); fi
  code=$(curl -sS -m 25 -A "$UA" "${RH[@]}" -o "${fn}.body" -D "${fn}.hdr" -w '%{http_code} %{size_download} %{remote_ip}' "$url" || echo FAIL)
  echo "$lbl -> $code"
}
g pay_direct 'https://pay.tw.coupang.com/join/loyalty/loyalty-registration' ''
g pay_root 'https://pay.tw.coupang.com/' ''
g pay_tg 'https://pay-tw-coupang-com.translate.goog/join/loyalty/loyalty-registration?_x_tr_sl=auto&_x_tr_tl=en&_x_tr_hl=en' ''
g pay_root_tg 'https://pay-tw-coupang-com.translate.goog/?_x_tr_sl=auto&_x_tr_tl=en&_x_tr_hl=en' ''
g pay_jina 'https://r.jina.ai/https://pay.tw.coupang.com/join/loyalty/loyalty-registration' ''
g ck_root 'https://checkout.coupang.com/' ''
g ck_join 'https://checkout.coupang.com/join/loyalty/loyalty-registration' ''
g loy_tg 'https://loyalty-tw-coupang-com.translate.goog/loyalty/node/sign-up/payment-method?_x_tr_sl=auto&_x_tr_tl=en&_x_tr_hl=en' ''
for hp in /join/loyalty/loyalty-registration /join/loyalty /join/enroll /join/payment /join/loyalty/; do
  fn="out/hostov_$(echo $hp|tr '/' '_')"
  code=$(curl -sS -m 20 -A "$UA" -H 'Host: pay.tw.coupang.com' -o "$fn.body" -w '%{http_code} %{size_download} %{remote_ip}' "https://checkout.coupang.com$hp" || echo FAIL)
  echo "HOSTOV $hp -> $code"
done
echo "--- denied checks ---"
for f in out/*.body; do if grep -qi 'access denied' "$f"; then echo "DENIED $f"; else echo "BODY $f $(wc -c <"$f")"; fi; done
echo "--- js and nextdata ---"
for f in out/*.body; do grep -qi 'access denied' "$f" && continue
  grep -oE '__NEXT_DATA__' "$f" >/dev/null 2>&1 && echo "NEXTDATA $f"
  grep -oE 'https?://[^"<> ]+\.js[^"<> ]*|/[A-Za-z0-9_./-]+\.js[^"<> ]*' "$f" 2>/dev/null
done | sort -u > out/jsurls.txt
wc -l out/jsurls.txt
i=0
while read -r u; do
  i=$((i+1)); [ $i -gt 150 ] && break
  case "$u" in
    http*) url="$u";;
    /*) url="https://pay.tw.coupang.com$u";;
    *) continue;;
  esac
  b="out/js_$(echo "$url" | md5sum | cut -c1-10).js"
  c1=$(curl -sS -m 20 -A "$UA" -H 'Referer: https://pay.tw.coupang.com/' -o "$b" -w '%{http_code} %{size_download}' "$url" || echo FAIL)
  echo "JS $url -> $c1"
  c2=$(curl -sS -m 20 -A "$UA" -H 'Referer: https://pay.tw.coupang.com/' -o "${b}.map" -w '%{http_code} %{size_download}' "$url.map" || echo FAIL)
  echo "MAP $url.map -> $c2"
done < out/jsurls.txt
echo "--- grep ---"
grep -rniE 'client_secret|clientsecret|paypal|adyen|stripe|sk_live|pk_live|merchantId|merchant_id|paypay|linepay|jko|ctbc|worldpay|secret|apiKey|api_key|accessToken' out/ --include='*.js' --include='*.json' --include='*.body' 2>/dev/null | grep -v '/out.log' | grep -viE 'access denied' | head -600 > out/grep.txt
wc -l out/grep.txt
echo "--- nextdata snippets ---"
grep -rhoE 'paymentMethodUrl[^,}]*|paymentMethods?[^,}]*' out/*.body 2>/dev/null | head -20
echo done $(date -u)
