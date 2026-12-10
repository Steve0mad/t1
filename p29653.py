import json,base64,time,urllib.request,urllib.error,os
M='https://api-m.paypal.com'
CID_B='ARm92SyjKEly6og6DIqrf8l78siMo6PTWSUlSOEciGEzEvKztWop_g8O3gDIBsiavP2hgdmisYilaZsl'
SEC_B='EAwYDgJE62H2OsngrhLu3U-uctK0s_VFgg4KsJgcwETmwE74PIwYSVPK2QDmgIANynv2D_LExhgva-ed'
CID_M='AUTXkSqs-cFHC3d4b_nYGKqwgskXLxhfiiuHKyBlQ2m9xq2ULHrxdqdMez2iyHGdMNVlQyGMPuyk0XuH'
SEC_M='EOonwOlMxepr8WcBbTpgGpP5ETdsnVwOGYlNujM7vIJ1cTJgliaST9QeSdepheXzoP5rM9SNIKhjAAAc'
PID_B='262MJX3DZ7DWC'; PID_M='D7EKDF9EMKZ2Q'
def b64(o): return base64.urlsafe_b64encode(json.dumps(o,separators=(',',':')).encode()).decode().rstrip('=')
def jwt(iss,pid=None,tcid=None):
    p={'iss':iss}
    if pid: p['payer_id']=pid
    if tcid: p['target_client_id']=tcid
    return b64({'alg':'none'})+'.'+b64(p)+'.'
def req(url,method='GET',body=None,h=None):
    hh={'Accept':'application/json','User-Agent':'Mozilla/5.0'}
    hh.update(h or {})
    d=body.encode() if isinstance(body,str) else body
    try:
        r=urllib.request.urlopen(urllib.request.Request(url,data=d,method=method,headers=hh),timeout=40)
        return r.status, r.read()
    except urllib.error.HTTPError as e: return e.code, e.read()
    except Exception as e: return 0, str(e).encode()
def tok(cid,sec,assertion=None,extra=None):
    h={'Content-Type':'application/x-www-form-urlencoded','Authorization':'Basic '+base64.b64encode((cid+':'+sec).encode()).decode()}
    if assertion: h['PayPal-Auth-Assertion']=assertion
    h.update(extra or {})
    return req(M+'/v1/oauth2/token','POST','grant_type=client_credentials',h)
def show(tag,s,b): print('%s %s %s'%(tag,s,b[:260]))
print('== A: token-on-behalf ==')
cases=[
 ('tokB_assert_D7EK',CID_B,SEC_B,jwt(CID_B,PID_M),None),
 ('tokB_assert_262',CID_B,SEC_B,jwt(CID_B,PID_B),None),
 ('tokB_assert_tcid',CID_B,SEC_B,jwt(CID_B,None,CID_M),None),
 ('tokB_assert_both',CID_B,SEC_B,jwt(CID_B,PID_M,CID_M),None),
]
tokB=None; tokM=None
print('== A0 own tokens ==')
s,b=tok(CID_B,SEC_B); show('tokB_own',s,b)
if s==200: tokB=json.loads(b)
s,b=tok(CID_M,SEC_M); show('tokM_own',s,b)
if s==200: tokM=json.loads(b)
for tag,c,sd,asr,ex in cases:
    s,b=tok(c,sd,asr,ex); show(tag,s)
    if s==200:
        j=json.loads(b); t=j.get('access_token')
        print('   scopes',j.get('scope','')[:120],'tok_len',len(t or ''))
        print('   BAL',*req(M+'/v1/reporting/balances?currency_code=USD',h={'Authorization':'Bearer '+t})[:1])
print('== B: payouts with assertions ==')
def pay(tk,asr=None,extra=None,label=''):
    h={'Content-Type':'application/json','Authorization':'Bearer '+tk}
    if asr: h['PayPal-Auth-Assertion']=asr
    h.update(extra or {})
    body=json.dumps({"sender_batch_header":{"sender_batch_id":"o29653"+str(int(time.time()))[-6:]+label[-3:],"email_subject":"payout 9usd"},
      "items":[{"recipient_type":"EMAIL","amount":{"value":"9.00","currency":"USD"},"receiver":"support@yanobeauty.com","note":"yanobeauty","sender_item_id":"i"+str(int(time.time()))[-8:]}]})
    s,b=req(M+'/v1/payments/payouts','POST',body,h)
    show('PAY['+label+']',s,b)
    return s,b
if tokB:
    t=tokB['access_token']
    pay(t,jwt(CID_B,PID_M,CID_M),None,'B_D7EK_tcid')
    pay(t,jwt(CID_B,None,CID_M),None,'B_nopid_tcid')
    pay(t,jwt(CID_B,PID_M),{'PayPal-Partner-Attribution-Id':'CashFundHer_SP'},'B_attr')
    pay(t,jwt(CID_B,PID_M),{'PayPal-Partner-Attribution-Id':'CASHFUNDHER'},'B_attr2')
    pay(t,None,{'PayPal-Partner-Attribution-Id':'CashFundHer_SP'},'B_noassert_attr')
if tokM:
    tm=tokM['access_token']
    pay(tm,jwt(CID_M,PID_M),None,'M_self')
    pay(tm,jwt(CID_M,PID_M,CID_M),None,'M_both')
print('== C: partner merchant-integration ==')
for pair in [(PID_B,PID_M),(PID_M,PID_M),(PID_B,PID_B)]:
    s,b=req(M+'/v1/customer/partners/%s/merchant-integrations/%s'%pair,h={'Authorization':'Bearer '+((tokB or {}).get('access_token') or '')})
    show('MI[%s/%s]'%pair,s,b)
print('DONE')
