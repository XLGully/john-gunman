"""Local-only Studio HQ. Run via Open Studio HQ.cmd at the repository root."""
import hashlib, io, json, mimetypes, os, re, subprocess, sys, threading, wave, webbrowser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit
from zipfile import ZipFile
from versions import inspect_build

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
GAME = ROOT / 'godot'
CONFIG = GAME / 'data/studio.json'
ENGINE = Path(os.environ.get('GODOT_BIN', Path.home() / 'Desktop/GAMING/Godot_v4.5.1-stable_win64.exe/Godot_v4.5.1-stable_win64.exe'))
BASE = 'b2b49fadda31b10ec78b098aa4f47a38878a97b9'
HOST = '127.0.0.1'
PORT = int(os.environ.get('STUDIO_PORT', '48736'))
URL = f'http://{HOST}:{PORT}'
LOCK = threading.Lock()
LIMIT = 48000000
HUD = 'health steroids combo aura medals medal_text ammo crosshair reload hostiles controls downed wave announcements style headshot landing messages aura_tint augment_art augment_details'.split()
DEFAULTS = dict(controller=dict(layout='standard',speed=180,deadzone=0.18,invert=False), hud=dict.fromkeys(HUD, True) | dict(medal_seconds=2, medal_position='left'),
                voice=dict(source='auto', story=True, aura_start=True, aura_end=True, explosion=True,
                           medals=True, reload=False, subtitles=True, disabled_lines=[]),
                mix=dict(voice_db=0, sfx_db=0, duck_db=-12), sounds={})

def catalogue():
    source = (GAME/'systems/aura_quips.gd').read_text('utf8')
    clips = json.loads(re.search(r'const CLIPS := (\{.*?\n\})', source, re.S)[1].replace(',\n}', '\n}'))
    quotes = {'audio/voice/john_gunman/'+v:k for k,v in clips.items()}
    result = {}
    for file in sorted((GAME/'audio').rglob('*')):
        name = file.relative_to(GAME).as_posix()
        if name.startswith('audio/studio/') or file.suffix.lower() not in ('.wav','.mp3','.ogg'):
            continue
        group = file.parent.name
        result['res://'+name] = (file, group, quotes.get(name, ''))
    for file in sorted((HERE/'preview/sfx').glob('*.wav')):
        result['sfx/'+file.stem] = (file, 'effects', '')
    return result

def digest(raw):
    return hashlib.sha256(raw).hexdigest()

def settings():
    data = json.loads(CONFIG.read_text('utf-8-sig'))
    return {k: v | data.get(k,{}) for k,v in DEFAULTS.items()}

def check(ok, message='Invalid settings'):
    if not ok:
        raise ValueError(message)

def validate(cfg, bank):
    check(cfg.keys() == DEFAULTS.keys())
    pad = cfg['controller']
    check(pad['layout'] in ('standard','southpaw') and 60 <= pad['speed'] <= 420 and .05 <= pad['deadzone'] <= .45)
    for group in ('voice','hud','mix','controller'):
        check(cfg[group].keys() == DEFAULTS[group].keys())
        for k,v in DEFAULTS[group].items():
            if type(v) is bool:
                check(type(cfg[group][k]) is bool)
    check(cfg['voice']['source'] in ('auto','tts','recorded'))
    check(cfg['hud']['medal_position'] in ('left','center'))
    check(.1 <= cfg['hud']['medal_seconds'] <= 8)
    for k,v in cfg['mix'].items():
        check(-80 <= v <= (0 if k=='duck_db' else 12))
    lines = cfg['voice']['disabled_lines']
    check(isinstance(lines,list) and all(line in {b[2] for b in bank.values()} for line in lines))
    for key, path in cfg['sounds'].items():
        check(key in bank and re.fullmatch(r'res://audio/studio/[a-f0-9]{64}\.wav',path)
              and (GAME/path[6:]).is_file(), 'Unknown replacement')

def launch(which):
    check(ENGINE.is_file(), 'Set GODOT_BIN to Godot 4.5.1')
    check(which in ('current','baseline'))
    project = GAME
    if which == 'baseline':
        folder = ROOT/'.local'/('reference-'+BASE[:7])
        project = folder/'godot'
        if not (folder/'import.ok').exists():
            arc = subprocess.check_output(['git','-c','safe.directory='+ROOT.as_posix(),'archive','--format=zip',BASE,'godot'],cwd=ROOT)
            with ZipFile(io.BytesIO(arc)) as z:
                z.extractall(folder)
            subprocess.run([ENGINE,'--headless','--path',project,'--import','--recovery-mode'],check=True,timeout=180)
            (folder/'import.ok').touch()
    logs = ROOT/'.local'
    logs.mkdir(exist_ok=True)
    args = [ENGINE,'--path',project,'--log-file',logs/('play-'+which+'.log')]
    if which == 'current':
        args.extend(['--','--studio-build='+inspect_build()['build']])
    subprocess.Popen(args,cwd=project)
    return {'message':'Started '+str(project)}

class Handler(BaseHTTPRequestHandler):
    def send(self, data, mime='application/json', status=200):
        if not isinstance(data,bytes):
            data = json.dumps(data).encode()
        self.send_response(status)
        self.send_header('Content-Type',mime)
        self.send_header('Cache-Control','no-store')
        self.send_header('X-Content-Type-Options','nosniff')
        self.send_header('X-Frame-Options','DENY')
        self.send_header('Content-Length',str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        if self.headers.get('Host') != URL[7:]:
            return self.send_error(403)
        route = urlsplit(self.path).path
        if route in ('/state','/versions'):
            try:
                with LOCK:
                    if route == '/versions':
                        return self.send(inspect_build())
                    bank = catalogue()
                    cfg = settings()
                    return self.send(dict(root=str(ROOT), config=cfg, rev=digest(CONFIG.read_bytes()),
                        clips=[dict(key=k, group=g, text=t, file=f.name, url='/audio/'+digest(k.encode()))
                               for k,(f,g,t) in bank.items()],baseline=BASE[:7]))
            except Exception as e:
                return self.send(dict(error=str(e)),status=500)
        if route in ('/','/index.html','/desk.js','/desk.css','/preview/hud.png','/preview/augments.png'):
            file = HERE/(route[1:] or 'index.html')
        elif route.startswith('/audio/'):
            file = next((v[0] for k,v in catalogue().items() if route=='/audio/'+digest(k.encode())),None)
        elif re.fullmatch(r'/swap/[a-f0-9]{64}\.wav',route):
            file = GAME/'audio/studio'/route.split('/')[-1]
        else:
            file = None
        if not file or not file.is_file():
            return self.send_error(404)
        mime = {'.js':'text/javascript','.html':'text/html; charset=utf-8','.wav':'audio/wav'}.get(file.suffix,mimetypes.guess_type(file)[0])
        self.send(file.read_bytes(),mime)

    def do_POST(self):
        if self.headers.get('Host') != URL[7:] or self.headers.get('Origin') != URL or self.headers.get('X-Studio') != '1':
            return self.send_error(403)
        try:
            length = int(self.headers['Content-Length'])
            check(0 < length <= LIMIT,'File too large (48 MB maximum)')
            raw = self.rfile.read(length)
            with LOCK:
                if self.path == '/upload':
                    with wave.open(io.BytesIO(raw)) as wav:
                        check(wav.getsampwidth()==2 and wav.getnchannels() in (1,2)
                              and 8000<=wav.getframerate()<=96000 and wav.getnframes()>0
                              and len(wav.readframes(wav.getnframes()))==wav.getnframes()*2*wav.getnchannels(),
                              'Use 16-bit PCM mono or stereo WAV')
                    file = GAME/'audio/studio'/(digest(raw)+'.wav')
                    file.parent.mkdir(parents=True, exist_ok=True)
                    if not file.exists():
                        file.write_bytes(raw)
                    return self.send(dict(path='res://audio/studio/'+file.name))
                obj = json.loads(raw)
                if self.path == '/launch':
                    return self.send(launch(obj['target']))
                check(self.path == '/save')
                check(obj['rev']==digest(CONFIG.read_bytes()),'Settings changed elsewhere. Reload Studio before saving.')
                validate(obj['config'],catalogue())
                temp = CONFIG.with_suffix('.json.tmp')
                temp.write_text(json.dumps(obj['config'],indent=2)+'\n','utf8')
                temp.replace(CONFIG)
                self.send(dict(rev=digest(CONFIG.read_bytes())))
        except Exception as e:
            self.send(dict(error=str(e)),status=400)

if __name__ == '__main__':
    try:
        server = ThreadingHTTPServer((HOST,PORT),Handler)
    except OSError:
        from urllib.request import urlopen
        with urlopen(URL+'/state',timeout=3) as response:
            check(json.load(response)['root']==str(ROOT),'Port in use by another checkout. Close its Studio first.')
        webbrowser.open(URL+'/#director')
        sys.exit()
    print('Studio HQ',URL,'|',ROOT,'\nKeep this window open while using Studio.',flush=True)
    if '--no-browser' not in sys.argv:
        webbrowser.open(URL+'/#director')
    server.serve_forever()

