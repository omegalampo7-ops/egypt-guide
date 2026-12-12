#!/usr/bin/env python3
"""Evaluate one expression inside the app's WebView page over the devtools websocket.
Usage: wseval.py <port> <expression>  -> prints "IFRAME <value>" (or "WSERR ...").
The app is a debug build, so its WebView exposes devtools; the page URL alone never shows the
YouTube iframe, so the iframe's own src is the only place the video id and the second really appear."""
import base64, json, os, socket, struct, sys, urllib.request

def ws_connect(wsurl):
    rest = wsurl[5:]
    hostport, path = rest.split('/', 1)
    host, port = hostport.rsplit(':', 1)
    s = socket.create_connection((host, int(port)), 10); s.settimeout(20)
    key = base64.b64encode(os.urandom(16)).decode()
    s.sendall(("GET /%s HTTP/1.1\r\nHost: %s:%s\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n"
               "Sec-WebSocket-Key: %s\r\nSec-WebSocket-Version: 13\r\n\r\n" % (path, host, port, key)).encode())
    buf = b''
    while b'\r\n\r\n' not in buf:
        chunk = s.recv(4096)
        if not chunk: raise IOError('handshake closed')
        buf += chunk
    if b' 101 ' not in buf.split(b'\r\n')[0]: raise IOError('handshake: %r' % buf[:120])
    return s

def send_text(s, text):
    p = text.encode(); m = os.urandom(4); h = bytearray([0x81]); n = len(p)
    if n < 126: h.append(0x80 | n)
    elif n < 65536: h.append(0x80 | 126); h += struct.pack('>H', n)
    else: h.append(0x80 | 127); h += struct.pack('>Q', n)
    s.sendall(bytes(h) + m + bytes(b ^ m[i % 4] for i, b in enumerate(p)))

def recv_frame(s):
    def rd(n):
        b = b''
        while len(b) < n:
            c = s.recv(n - len(b))
            if not c: raise EOFError('closed')
            b += c
        return b
    h = rd(2); op = h[0] & 0x0f; ln = h[1] & 0x7f
    if ln == 126: ln = struct.unpack('>H', rd(2))[0]
    elif ln == 127: ln = struct.unpack('>Q', rd(8))[0]
    mask = rd(4) if h[1] & 0x80 else None
    p = rd(ln)
    if mask: p = bytes(b ^ mask[i % 4] for i, b in enumerate(p))
    return op, p

def main():
    port = sys.argv[1]; expr = sys.argv[2]
    try:
        targets = json.load(urllib.request.urlopen('http://127.0.0.1:%s/json' % port, timeout=15))
    except Exception as e:
        print('WSERR targets unreadable: %s' % e); return 1
    pages = [t for t in targets if t.get('webSocketDebuggerUrl')]
    page = next((t for t in pages if str(t.get('url', '')).startswith('file://')), pages[0] if pages else None)
    if not page:
        print('WSERR no page target'); return 1
    try:
        s = ws_connect(page['webSocketDebuggerUrl'])
        send_text(s, json.dumps({'id': 1, 'method': 'Runtime.evaluate',
                                 'params': {'expression': expr, 'returnByValue': True}}))
        for _ in range(40):
            op, payload = recv_frame(s)
            if op == 8: break
            if op not in (1, 0): continue
            try: msg = json.loads(payload.decode('utf-8', 'replace'))
            except Exception: continue
            if msg.get('id') == 1:
                res = msg.get('result', {})
                val = res.get('result', {}).get('value', res)
                print('IFRAME %s' % (val,)); return 0
        print('WSERR no answer'); return 1
    except Exception as e:
        print('WSERR %s' % e); return 1

if __name__ == '__main__':
    sys.exit(main())
