# 사용법: python make_font.py <원본 을지로체 BMEULJIROTTF.ttf> <출력 S1KR_Hangul.ttf>   (pip install fonttools)
# 을지로체의 글리프 번호를 START 이후로 옮긴 파생 폰트를 만든다 (모양은 그대로).
# 이유: 게임의 TMP 폰트에는 원본 폰트의 글리프 번호로 미리 구운 글자가 들어 있어서, 번호가 겹치면 E가 C로, 7이 5로 보인다.
import sys
from fontTools.ttLib import TTFont
from fontTools.ttLib.tables._g_l_y_f import Glyph
START=4096
src,dst=sys.argv[1:3]
f=TTFont(src,lazy=False,recalcTimestamp=False)
for t in list(f.keys()):
    if t in('VDMX','hdmx','LTSH','DSIG'): del f[t]; continue
    if t!='GlyphOrder':
        try: f[t].ensureDecompiled()
        except AttributeError: f[t]
glyf=f['glyf']; order=f.getGlyphOrder(); [glyf[g] for g in order]
pads=['pad%04d'%i for i in range(START-1)]
new=[order[0]]+pads+order[1:]
for p in pads:
    glyf.glyphs[p]=Glyph(); f['hmtx'].metrics[p]=(0,0)
f.setGlyphOrder(new); glyf.glyphOrder=new
if hasattr(glyf,'_reverseGlyphOrder'): glyf._reverseGlyphOrder={}
f['post'].formatType=3.0
NAME='S1KR Hangul'
for r in list(f['name'].names):
    if r.nameID in(1,4,16): r.string=NAME
    elif r.nameID==6: r.string='S1KRHangul'
    elif r.nameID==3: r.string='1.001;S1KR;S1KRHangul'
    elif r.nameID==5: r.string='Version 1.001'
    elif r.nameID==7: f['name'].names.remove(r)
f.save(dst)
