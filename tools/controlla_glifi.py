#!/usr/bin/env python3
"""Controlla che ogni carattere dei testi del gioco esista nei font (niente quadratini).

Uso: python3 tools/controlla_glifi.py
- Barlow Semi Condensed (testi): tutte le stringhe di scripts/*.gd e delle pagine web.
- Limelight (titoli art déco) e Federo (scritte déco): le stringhe delle righe che li usano
  (font_t / font_d nei .gd, Label3D con Limelight, classi CSS con il font 'Deco').
Esce con errore se manca qualcosa.
"""
import glob, os, re, sys
from fontTools.ttLib import TTFont

R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
tutti, deco_t, deco_d = [], [], []
for f in glob.glob(R + '/scripts/*.gd'):
    for riga in open(f, encoding='utf-8'):
        if riga.strip().startswith('#'):
            continue
        s = re.findall(r'"((?:[^"\\]|\\.)*)"', riga)
        s = [re.sub(r'\[/?[a-z=0-9#]+\]', '', x) for x in s if not x.startswith('res://')]
        tutti += s
        if 'font_t' in riga or 'Limelight' in riga:
            deco_t += s
        if 'font_d' in riga:
            deco_d += s
# testi Label3D in Limelight e titoli delle pagine del regolamento (scritti con font_t)
for f in [R + '/scripts/guida.gd']:
    deco_t += re.findall(r'"titolo": "([^"]*)"', open(f, encoding='utf-8').read())
deco_t += ['LISTA NERA', '0123456789', 'R.I.P.', 'GUERRA DI MAFIA - RITMO DOPPIO']
for f in [R + '/web/shell.html', R + '/web/telefono.html', R + '/web/js/telefono.js']:
    src = open(f, encoding='utf-8').read()
    src = re.sub(r'(?<![:\'"])//[^\n]*', '', src)
    s = re.findall(r">([^<>{}]+)<", src) + re.findall(r"'((?:[^'\\\n]|\\.)*)'", src) + re.findall(r'`([^`]*)`', src)
    tutti += s
deco_t += ['FAMILY BUSINESS', 'la tua mano segreta', 'HAI VINTO!', 'Vince ', 'Pareggio', 'PUOI RISPONDERE', 'TOCCA A TE',
           'Mossa inviata...', 'Si aspettano le risposte', 'Turno di ', 'GUERRA x2', 'LISTA NERA', ' gioca']
def controlla(font, testi):
    cmap = TTFont(font).getBestCmap()
    car = set(''.join(testi)) - set('\n\t\r^\\')
    manca = sorted(ch for ch in car if ord(ch) not in cmap and ord(ch) > 31)
    nome = os.path.basename(font)
    if manca:
        print(f'{nome}: mancano {"".join(manca)!r} ' + ' '.join(f'U+{ord(c):04X}' for c in manca))
        return 1
    print(f'{nome}: tutti i {len(car)} caratteri ci sono')
    return 0
err = 0
for f in glob.glob(R + '/assets/font/BarlowSemiCondensed-*.ttf'):
    err += controlla(f, tutti)
err += controlla(R + '/assets/font/Limelight-Regular.ttf', deco_t)
err += controlla(R + '/assets/font/Federo-Regular.ttf', deco_d)
sys.exit(1 if err else 0)
