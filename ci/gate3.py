import re
import sys
import xml.etree.ElementTree as ET

path = sys.argv[1]
root = ET.parse(path).getroot()
nodes = list(root.iter('node'))

def center(b):
    m = re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', b or '')
    if not m:
        return None
    x1, y1, x2, y2 = map(int, m.groups())
    return ((x1 + x2) // 2, (y1 + y2) // 2)

def has(frag):
    return any(frag in (n.get('text') or '') for n in nodes)

out = []
out.append('GATE=%d' % (1 if has('قبل ما تبدأ') else 0))
out.append('TERMS_LABEL=%d' % (1 if has('أوافق على شروط الاستخدام') else 0))
out.append('PRIVACY_LABEL=%d' % (1 if has('أوافق على سياسة الخصوصية') else 0))
out.append('TRANSFER_LABEL=%d' % (1 if has('موافق على نقل بياناتي') else 0))
out.append('PUBLIC_LINK=%d' % (1 if has('نسخة عامة') else 0))
out.append('REFUSED_SCREEN=%d' % (1 if has('من غير الموافقة') else 0))
out.append('TABBAR=%d' % (1 if (has('المرشدين') or has('حسابي')) else 0))

cbs = [n for n in nodes if (n.get('checkable') == 'true' or (n.get('class') or '').endswith('CheckBox'))]
out.append('CB_COUNT=%d' % len(cbs))
for i, n in enumerate(cbs[:3], start=1):
    c = center(n.get('bounds'))
    out.append('CB%dX=%d' % (i, c[0] if c else -1))
    out.append('CB%dY=%d' % (i, c[1] if c else -1))
    out.append('CB%dCHECKED=%s' % (i, n.get('checked') or 'false'))

btn = [n for n in nodes if 'يلا نبدأ' in (n.get('text') or '')]
if btn:
    c = center(btn[0].get('bounds'))
    out.append('BTNX=%d' % (c[0] if c else -1))
    out.append('BTNY=%d' % (c[1] if c else -1))
    out.append('BTNENABLED=%s' % (btn[0].get('enabled') or 'false'))
else:
    out.append('BTNX=-1')
    out.append('BTNY=-1')
    out.append('BTNENABLED=none')

ref = [n for n in nodes if (n.get('text') or '') == 'مش موافق']
if ref:
    c = center(ref[0].get('bounds'))
    out.append('REFX=%d' % (c[0] if c else -1))
    out.append('REFY=%d' % (c[1] if c else -1))
else:
    out.append('REFX=-1')
    out.append('REFY=-1')

print('\n'.join(out))
