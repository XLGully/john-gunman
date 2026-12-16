"""Apply the Arcade Lab's exported names to tuning without changing other settings."""
from pathlib import Path
import json, sys, re
root = Path(__file__).resolve().parents[1]
target = root / 'godot/data/tuning_ext.json'
if len(sys.argv) != 2:
    raise SystemExit('Usage: python tools/medals.py medals.json')
def unique(pairs):
    d = dict(pairs)
    if len(d) != len(pairs):
        raise ValueError('Duplicate keys')
    return d
names = json.loads(Path(sys.argv[1]).read_text(encoding='utf-8-sig'), object_pairs_hook=unique)['medals']['named_streaks']
if not isinstance(names,dict) or not names or not all(re.fullmatch('[1-9][0-9]{0,3}',k) and isinstance(v,str) and v.strip() and len(v)<=45 and v.isprintable() for k,v in names.items()):
    raise ValueError('Use unique positive kill counts and short nonempty labels.')
source = target.read_bytes().decode('utf-8')
expected = json.loads(source)
expected['medals']['named_streaks'] = names
start = re.search(r'"named_streaks"\s*:\s*',source).end()
_,end = json.JSONDecoder().raw_decode(source,start)
result = source[:start]+json.dumps(names,ensure_ascii=False)+source[end:]
if json.loads(result) != expected:
    raise ValueError('Unexpected tuning changes')
if target.read_bytes() != source.encode():
    raise RuntimeError('Tuning changed while reading')
temp = target.with_suffix('.json.tmp')
with temp.open('xb') as out:
    out.write(result.encode())
temp.replace(target)
print('Updated',len(names),'named streaks.')

