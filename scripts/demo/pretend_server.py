# Test only: a pretend phone server on this machine, used to take pictures of the app with made up people
import socket,re,random,sys,threading,time
s=socket.socket(socket.AF_INET,socket.SOCK_DGRAM);s.bind(('127.0.0.1',5099))
contact=None;dlg={}
def hdr(m,n): 
    r=re.search(r'(?im)^'+n+r'\s*:\s*(.*?)\r$',m); return r[1] if r else ''
def resp(m,code,txt,extra='',body=''):
    h=m.split('\r\n\r\n')[0]; vias='\r\n'.join(l for l in h.split('\r\n') if l.lower().startswith(('via:','v:')))
    to=hdr(m,'To'); 
    if 'tag=' not in to and code>100: to+=';tag=srv1'
    return f'SIP/2.0 {code} {txt}\r\n{vias}\r\nFrom: {hdr(m,"From")}\r\nTo: {to}\r\nCall-ID: {hdr(m,"Call-ID")}\r\nCSeq: {hdr(m,"CSeq")}\r\n{extra}Content-Length: {len(body)}\r\n\r\n{body}'
def req(method,user,name,body='',ctype='',cid=None,cseq=1,totag='',branch=None):
    cid=cid or f'{random.random()}'[2:]; branch=branch or 'z9hG4bK'+f'{random.random()}'[2:]
    d='demo.telrei.com'
    return cid,branch,f'{method} {contact} SIP/2.0\r\nVia: SIP/2.0/UDP 127.0.0.1:5099;branch={branch};rport\r\nMax-Forwards: 70\r\nFrom: "{name}" <sip:{user}@{d}>;tag=t{cid[:6]}\r\nTo: <sip:201@{d}>{totag}\r\nCall-ID: {cid}\r\nCSeq: {cseq} {"INVITE" if method=="CANCEL" else method}\r\nContact: <sip:{user}@127.0.0.1:5099>\r\n'+(f'Content-Type: {ctype}\r\n' if body else '')+f'Content-Length: {len(body.encode())}\r\n\r\n{body}'
SDP='v=0\r\no=- 1 1 IN IP4 127.0.0.1\r\ns=x\r\nc=IN IP4 127.0.0.1\r\nt=0 0\r\nm=audio 40000 RTP/SAVP 0 101\r\na=rtpmap:0 PCMU/8000\r\na=rtpmap:101 telephone-event/8000\r\na=crypto:1 AES_CM_128_HMAC_SHA1_80 inline:WVNfX19zZW1jdGwgKCkgewkyMjA7fQp9CnVubGVz\r\n'
def send(x): s.sendto(x.encode(),dst)
dst=None
def cmd():
    for l in sys.stdin:
        p=l.rstrip('\n').split('|')
        if p[0]=='msg': send(req('MESSAGE',p[1],p[2],p[3],'text/plain')[2])
        if p[0] in('ring','miss'):
            cid,br,m=req('INVITE',p[1],p[2],SDP,'application/sdp'); send(m); dlg['last']=(cid,br,p)
            if p[0]=='miss': time.sleep(1.2); send(req('CANCEL',p[1],p[2],cid=cid,branch=br)[2])
        if p[0]=='bye': cid,br,q=dlg['last']; send(req('BYE',q[1],q[2],cid=cid,cseq=2,totag=dlg.get('tt',''))[2])
threading.Thread(target=cmd,daemon=True).start()
while 1:
    d,a=s.recvfrom(65535); m=d.decode('utf8','replace')
    if not m.strip(): continue
    l=m.split('\r\n')[0]; print('<',l,flush=True)
    if l.startswith('REGISTER'):
        contact=re.search(r'<(sip:[^>]+)>',hdr(m,'Contact'))[1]; contact='sip:201@%s:%d'%a; dst=a
        s.sendto(resp(m,200,'OK',f'Contact: {hdr(m,"Contact")};expires=3600\r\nExpires: 3600\r\n').encode(),a)
    elif l.startswith('INVITE'):
        s.sendto(resp(m,180,'Ringing').encode(),a)
        if 'telrei' in l: 
            time.sleep(1.5); 
            k=re.search(r'a=crypto:.*',m); s.sendto(resp(m,200,'OK','Contact: <sip:x@127.0.0.1:5099>\r\nContent-Type: application/sdp\r\n',SDP).encode(),a)
    elif l.startswith('SIP/2.0 200') and 'INVITE' in hdr(m,'CSeq'):
        tt=re.search(r';tag=[^;>\s]+',hdr(m,'To')); dlg['tt']=tt[0] if tt else ''; q=dlg['last'][2]
        send(req('ACK',q[1],q[2],cid=hdr(m,'Call-ID'),totag=dlg['tt'])[2])
    elif not l.startswith('SIP/2.0') and not l.startswith('ACK'):
        s.sendto(resp(m,200 if not l.startswith(('SUBSCRIBE','PUBLISH')) else 489,'OK').encode(),a)
