#!/usr/bin/env python3
"""Ricava le carte di Family Business dal modulo TTS e rifà i titoli in italiano nello stile originale.
Uso: python3 fai_carte.py <cartella Mods estratta> <cartella uscita>
- carte azione: tolti i titoli inglesi (lettere gialle in verticale o rosse in orizzontale), rifatti in italiano
- mafiosi: ritagliati così come sono (nomi propri)
"""
import sys, os, json
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFont

MODS, OUT = sys.argv[1], sys.argv[2]
FONT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'font')
os.makedirs(OUT + '/azioni', exist_ok=True)
os.makedirs(OUT + '/mafiosi', exist_ok=True)

d = json.load(open(MODS + '/Workshop/902999388.json'))
imgs = os.listdir(MODS + '/Images')
def trova(url):
    h = url.rstrip('/').split('/')[-1]
    for f in imgs:
        if f.split('.')[0].endswith(h):
            return MODS + '/Images/' + f
decks = {}
def giro(o):
    for x in o:
        for k, v in (x.get('CustomDeck') or {}).items():
            decks[k] = v
        giro(x.get('ContainedObjects', []))
giro(d['ObjectStates'])

# indice nel foglio 10x7 -> tipo
TIPI = (['CON'] * 14 + ['CON_NP'] * 3 + ['CON_NF'] * 2 + ['CON_NN'] + ['DOP'] * 3 + ['PRI'] * 3 + ['INF'] * 5 + ['POT'] * 3 +
        ['LAT'] * 4 + ['SOF'] * 2 + ['INT'] * 2 + ['PRO'] * 2 + ['SOS'] * 2 + ['GUE', 'DGI', 'BUS', 'TRE', 'VEN', 'COV', 'AGG', 'ESE', 'RET', 'MAS'])
TITOLI = {
    'CON': ['CONTRATTO'], 'CON_NP': ['CONTRATTO'], 'CON_NF': ['CONTRATTO'], 'CON_NN': ['CONTRATTO'],
    'DOP': ['DOPPIO', 'CONTRATTO'], 'PRI': ['PRIORITARIO', 'CONTRATTO'],
    'INF': ['INFLUENZA', 'DI FAMIGLIA'], 'POT': ['POTERE', 'MAFIOSO'], 'SOF': ['SOFFIATA'], 'COV': ['COVO', 'SICURO'],
    'LAT': ['LATITANZA'], 'INT': ['INTRIGO'], 'PRO': ['PROTEZIONE', 'POLIZIA'], 'SOS': ['SOSTITUZIONE'],
    'GUE': ['GUERRA', 'DI MAFIA'], 'DGI': ['DOPPIO', 'GIOCO'], 'BUS': ['BUSTARELLA'], 'TRE': ['TREGUA'],
    'VEN': ['VENDETTA'], 'AGG': ['AGGUATO'], 'ESE': ['ESECUZIONE'], 'RET': ['RETATA', 'FEDERALE'],
    'MAS': ['MASSACRO', 'S. VALENTINO'],
}
NOTE = {'CON_NP': ['NO POTERE', 'MAFIOSO'], 'CON_NF': ['NO INFLUENZA', 'DI FAMIGLIA'], 'CON_NN': ['NO POTERE MAF.', 'NO INFLUENZA']}
TONDE = {'INF', 'POT', 'SOF', 'COV'}
S = 2  # carte salvate al doppio della risoluzione del modulo

GIALLO = (255, 236, 0)
ROSSO = (226, 30, 36)
CONTORNO = (40, 30, 30)


def maschere(a):
    r, g, b = [a[..., i].astype(int) for i in range(3)]
    giallo = (r > 200) & (g > 190) & (b < 120)
    rosso = (r > 170) & (g < 90) & (b < 90)
    blu = (b > 160) & (r < 90) & (g > 90) & (g < 200)
    return giallo, rosso, blu


def componente_maggiore(m):
    n, lab, st, _ = cv2.connectedComponentsWithStats(m.astype(np.uint8), 8)
    if n <= 1:
        return None, lab, st
    k = 1 + int(np.argmax(st[1:, cv2.CC_STAT_AREA]))
    return k, lab, st


def pulisci(cella, tonda, contratto=False):
    a = np.array(cella.convert('RGB'))
    h, w = a.shape[:2]
    giallo, rosso, blu = maschere(a)
    # illustrazione = la macchia più grande di pixel non bianchi, tolte le lettere; la forma è il suo inviluppo convesso
    lettere = giallo if not tonda else np.zeros_like(giallo)
    lettere = cv2.dilate(lettere.astype(np.uint8), np.ones((7, 7), np.uint8)) > 0
    nonbianco = (a.min(axis=2) < 225) & ~lettere
    if contratto:
        nonbianco &= ~(cv2.dilate(rosso.astype(np.uint8), np.ones((7, 7), np.uint8)) > 0)
    if tonda:
        # le scritte rosse sono staccate dal cerchio
        pass
    k, lab, st = componente_maggiore(nonbianco)
    pts = np.column_stack(np.where(lab == k))[:, ::-1].astype(np.int32)
    hull = cv2.convexHull(pts)
    forma = np.zeros((h, w), np.uint8)
    cv2.fillConvexPoly(forma, hull, 255)
    forma = cv2.dilate(forma, np.ones((5, 5), np.uint8))
    x, y, bw, bh = cv2.boundingRect(hull)
    k_ring, lab, st = componente_maggiore(rosso)
    dentro = forma > 0
    if tonda:
        testo = rosso & ~dentro
    else:
        testo = (giallo | (rosso & ~dentro) | (rosso & contratto))
    testo = cv2.dilate(testo.astype(np.uint8) * 255, np.ones((7, 7), np.uint8))
    # fuori dall'illustrazione: bianco; dentro: ricostruzione
    fuori = (testo > 0) & ~dentro
    a[fuori] = 255
    dentro_t = ((testo > 0) & dentro).astype(np.uint8) * 255
    if dentro_t.any():
        a = cv2.inpaint(a, dentro_t, 5, cv2.INPAINT_TELEA)
    # qualunque cosa fuori dalla forma torna bianca (residui di contorni)
    m2 = cv2.erode(forma, np.ones((3, 3), np.uint8)) == 0
    vicino_bordo = cv2.dilate(forma, np.ones((9, 9), np.uint8)) > 0
    a[m2 & ~vicino_bordo] = 255
    if not tonda:
        # ripassa il bordo blu dell'ovale (sotto le vecchie lettere era rovinato)
        cv2.polylines(a, [hull], True, (30, 30, 40), 9, cv2.LINE_AA)
        cv2.polylines(a, [hull], True, (0, 150, 225), 6, cv2.LINE_AA)
    return Image.fromarray(a), (x, y, bw, bh)


def colonna(dr, testo, x, y0, y1, larg, font_path, ruota=False, im=None):
    """lettere impilate in verticale, gialle con contorno scuro, fra y0 e y1 al centro x"""
    lettere = [c for c in testo]
    n = len(lettere)
    passo = (y1 - y0) / n
    dim = int(min(passo * 1.05, larg * 1.15))
    f = ImageFont.truetype(font_path, dim)
    strato = Image.new('RGBA', im.size, (0, 0, 0, 0))
    d2 = ImageDraw.Draw(strato)
    for i, c in enumerate(lettere):
        if c == ' ':
            continue
        cy = y0 + passo * (i + 0.5)
        d2.text((x, cy), c, font=f, fill=GIALLO, anchor='mm', stroke_width=max(2, dim // 22), stroke_fill=CONTORNO)
    if ruota:
        strato = strato.rotate(180)
    im.alpha_composite(strato)


def riga(im, righe, y, font_path, dim_max, larg, ruota=False, col=ROSSO, x0=None, allinea='l'):
    strato = Image.new('RGBA', im.size, (0, 0, 0, 0))
    d2 = ImageDraw.Draw(strato)
    W = im.size[0]
    dim = dim_max
    for t in righe:
        while ImageFont.truetype(font_path, dim).getlength(t) > larg and dim > 10:
            dim -= 2
    f = ImageFont.truetype(font_path, dim)
    for i, t in enumerate(righe):
        xx = x0 if x0 is not None else (W - f.getlength(t)) / 2
        d2.text((xx, y + i * dim * 1.0), t, font=f, fill=col, anchor='la', stroke_width=max(1, dim // 30), stroke_fill=(120, 10, 10))
    if ruota:
        strato = strato.rotate(180)
    im.alpha_composite(strato)


def fai_azioni():
    foglio = Image.open(trova(decks['2']['FaceURL'])).convert('RGB')
    cw, ch = foglio.width / 10, foglio.height / 7
    fatti = set()
    deco = FONT + '/Federo-Regular.ttf'
    titolo = FONT + '/Limelight-Regular.ttf'
    for i, t in enumerate(TIPI):
        if t in fatti:
            continue
        fatti.add(t)
        x, y = i % 10, i // 10
        cella = foglio.crop((int(x * cw), int(y * ch), int((x + 1) * cw), int((y + 1) * ch)))
        tonda = t in TONDE
        pul, (ox, oy, ow, oh) = pulisci(cella, tonda, t.startswith('CON_'))
        im = pul.resize((pul.width * S, pul.height * S), Image.LANCZOS).convert('RGBA')
        W, H = im.size
        ox, oy, ow, oh = ox * S, oy * S, ow * S, oh * S
        if tonda:
            righe = TITOLI[t]
            alto = oy - 14
            dim = int(min(78, (alto - 20) / max(1, len(righe))))
            riga(im, righe, 18, titolo, dim, W - 60, x0=30)
            riga(im, righe, 18, titolo, dim, W - 60, ruota=True, x0=30)
        else:
            cols = TITOLI[t]
            sx = ox - 8
            dx = W - (ox + ow) - 8
            spazio = max(40, min(sx, dx))
            larg = spazio / len(cols) if len(cols) > 1 else spazio
            y0, y1 = 16, H - 16
            if t in NOTE:
                y1 = H - 16
            for k, c in enumerate(cols):
                cx = 8 + larg * (k + 0.5)
                lim = y1 if len(c) > 7 else y0 + (y1 - y0) * len(c) / 9.5
                colonna(None, c, cx, y0, lim, larg, deco, im=im)
                colonna(None, c, cx, y0, lim, larg, deco, ruota=True, im=im)
            if t in NOTE:
                riga(im, NOTE[t], 14, titolo, 34, W - (8 + spazio) - 40, x0=8 + spazio + 30)
                riga(im, NOTE[t], 14, titolo, 34, W - (8 + spazio) - 40, ruota=True, x0=8 + spazio + 30)
        # bordo arrotondato della carta
        fondo = Image.new('RGBA', (W, H), (0, 0, 0, 0))
        mk = Image.new('L', (W, H), 0)
        ImageDraw.Draw(mk).rounded_rectangle((0, 0, W - 1, H - 1), radius=36, fill=255)
        fondo.paste(im, (0, 0), mk)
        ImageDraw.Draw(fondo).rounded_rectangle((2, 2, W - 3, H - 3), radius=34, outline=(60, 50, 60), width=4)
        fondo.save(f'{OUT}/azioni/{t}.webp', quality=88)
        print('azione', t, fondo.size)
    # dorso
    dorso = Image.open(trova(decks['2']['BackURL'])).convert('RGB').resize((400 * S, 564 * S), Image.LANCZOS)
    dorso.save(f'{OUT}/azioni/dorso.webp', quality=86)


def fai_mafiosi():
    foglio = Image.open(trova(decks['1']['FaceURL'])).convert('RGB')
    cw, ch = foglio.width / 10, foglio.height / 7
    # nel foglio ci sono 55 mafiosi: Murder Inc. ne ha uno in più (il 18, fuori dalle buste del modulo)
    fogli = [list(range(0, 9)), list(range(9, 18)), list(range(19, 28)), list(range(28, 37)), list(range(37, 46)), list(range(46, 55))]
    for i in range(54):
        s = fogli[i // 9][i % 9]
        x, y = s % 10, s // 10
        c = foglio.crop((int(x * cw), int(y * ch), int((x + 1) * cw), int((y + 1) * ch)))
        c.save(f'{OUT}/mafiosi/m{i:02d}.webp', quality=86)
    dorso = Image.open(trova(decks['1']['BackURL'])).convert('RGB').resize((400, 564), Image.LANCZOS)
    dorso.save(f'{OUT}/mafiosi/dorso.webp', quality=86)
    print('mafiosi ok')


fai_azioni()
fai_mafiosi()
