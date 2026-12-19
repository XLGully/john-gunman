"""Exercise the real local API against a throwaway Studio profile."""
from pathlib import Path
import http.client, json, sys, tempfile, threading
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
import server

def test():
    with tempfile.TemporaryDirectory() as tmp:
        real = server.GAME
        server.CONFIG = Path(tmp)/'studio.json'
        server.CONFIG.write_bytes((real/'data/studio.json').read_bytes())
        bank = server.catalogue()
        server.catalogue = lambda: bank
        server.GAME = Path(tmp)
        httpd = server.ThreadingHTTPServer((server.HOST,0),server.Handler)
        server.URL = 'http://127.0.0.1:'+str(httpd.server_port)
        threading.Thread(target=httpd.serve_forever,daemon=True).start()
        def request(route, body=None, status=200, origin=server.URL):
            conn = http.client.HTTPConnection(server.HOST,httpd.server_port,timeout=10)
            conn.request('GET' if body is None else 'POST','/'+route,body,{'Origin':origin,'X-Studio':'1'})
            response = conn.getresponse()
            data = response.read()
            conn.close()
            assert response.status==status,(response.status,data[:200])
            return json.loads(data) if data.startswith(b'{') else data
        try:
            state = request('state')
            assert sum(bool(c['text']) for c in state['clips'])==67
            sound = next(c for c in state['clips'] if c['file']=='m60.wav')
            original = request(sound['url'][1:])
            swap = (real/'audio/weapons/ak.wav').read_bytes()
            request('upload',b'bad audio',400)
            request('save',b'{}',403,'https://example.org')
            path = request('upload',swap)['path']
            assert request('swap/'+path.split('/')[-1])==swap
            cfg = state['config']
            cfg['sounds'][sound['key']]=path
            cfg['hud']['health']=False
            cfg['voice']['disabled_lines']=[next(c['text'] for c in state['clips'] if c['text'])]
            body = json.dumps(dict(config=cfg,rev=state['rev']))
            rev = request('save',body)['rev']
            request('save',body,400)
            assert request('state')['config']==cfg
            del cfg['sounds'][sound['key']]
            request('save',json.dumps(dict(config=cfg,rev=rev)))
            assert request(sound['url'][1:])==original
            assert sound['key'] not in request('state')['config']['sounds']
            print('PASS Studio save, conflict, audio preview, replacement, restore and origin checks')
        finally:
            httpd.shutdown()
            httpd.server_close()

if __name__=='__main__':
    test()
