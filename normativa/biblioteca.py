"""Biblioteca de ORION: legislación consolidada del BOE, jurisprudencia y documentos propios.
Todo se guarda y se busca en este ordenador. Solo se conecta al BOE cuando la persona pulsa descargar o actualizar."""
import email, email.policy, hashlib, html, json, os, re, sqlite3, threading, time, unicodedata, urllib.error, urllib.parse, urllib.request, zipfile
import xml.etree.ElementTree as ET
from pathlib import Path

BOE = os.environ.get("ORION_BOE", "https://www.boe.es/datosabiertos/api/legislacion-consolidada")
PAUSA = float(os.environ.get("ORION_BOE_PAUSA", ".4"))
# referencia, siglas con que se cita, palabra que debe aparecer en el título oficial (si no aparece, no se guarda)
BASICAS = [("BOE-A-1978-31229", "CE", "constitucion"), ("BOE-A-1889-4763", "CC", "codigo civil"), ("BOE-A-2000-323", "LEC", "enjuiciamiento civil"), ("BOE-A-1995-25444", "CP", "codigo penal"),
    ("BOE-A-1882-6036", "LECRIM", "enjuiciamiento criminal"), ("BOE-A-2015-10565", "LPAC", "procedimiento administrativo comun"), ("BOE-A-2015-10566", "LRJSP", "regimen juridico del sector publico"),
    ("BOE-A-1998-16718", "LJCA", "contencioso"), ("BOE-A-1985-12666", "LOPJ", "poder judicial"), ("BOE-A-2015-11430", "ET", "estatuto de los trabajadores"), ("BOE-A-2015-11724", "LGSS", "seguridad social"),
    ("BOE-A-2011-15936", "LRJS", "jurisdiccion social"), ("BOE-A-1995-24292", "LPRL", "riesgos laborales"), ("BOE-A-2000-15060", "LISOS", "infracciones y sanciones en el orden social"), ("BOE-A-2015-11719", "TREBEP", "empleado publico"),
    ("BOE-A-2017-12902", "LCSP", "contratos del sector publico"), ("BOE-A-2003-20977", "LGS", "subvenciones"), ("BOE-A-1985-5392", "LRBRL", "regimen local"), ("BOE-A-2003-23186", "LGT", "tributaria"),
    ("BOE-A-2018-16673", "LOPDGDD", "proteccion de datos"), ("BOE-A-1885-6627", "CCOM", "codigo de comercio"), ("BOE-A-2010-10544", "LSC", "sociedades de capital"), ("BOE-A-2007-20555", "TRLGDCU", "consumidores"),
    ("BOE-A-1994-26003", "LAU", "arrendamientos urbanos"), ("BOE-A-1960-10906", "LPH", "propiedad horizontal"), ("BOE-A-2020-4859", "TRLC", "concursal")]
MERCANTIL = [("BOE-A-1996-17533", "RRM", "registro mercantil"), ("BOE-A-2023-15135", "RDL 5/2023", "modificaciones estructurales"), ("BOE-A-1991-628", "LCD", "competencia desleal"), ("BOE-A-2007-12946", "LDC", "defensa de la competencia"),
    ("BOE-A-1996-8930", "TRLPI", "propiedad intelectual"), ("BOE-A-2001-23093", "LM", "marcas"), ("BOE-A-2015-8147", "LAC", "auditoria de cuentas"), ("BOE-A-2010-6737", "LPBC", "blanqueo de capitales")]
DEPORTE = [("BOE-A-2022-24430", "LD", "deporte"), ("BOE-A-1991-30862", "RFD", "federaciones deportivas"), ("BOE-A-1999-15686", "RSAD", "sociedades anonimas deportivas"), ("BOE-A-1985-12313", "RD 1006/1985", "deportistas profesionales"),
    ("BOE-A-2015-4780", "RDL 5/2015", "contenidos audiovisuales"), ("BOE-A-2007-13408", "LVD", "violencia"), ("BOE-A-2010-2978", "RPV", "violencia"), ("BOE-A-2021-21650", "LOAD", "dopaje"), ("BOE-A-1993-3995", "RDD", "disciplina deportiva")]
PREDEFINIDAS = BASICAS + MERCANTIL + DEPORTE
CARPETAS = {"Jurisprudencia": "sentencia", "Documentos": "documento", "Normativa": "norma", "Conversaciones de Claude": "conversacion", "Entrada": "documento"}
VACIAS = set("que con las los del una uno por para como mas pero sus sobre este esta esto cuando donde quien cual hay fue son ser era segun entre sin puede debe cuanto tiene tengo mi me el la de en y o a se al lo un es si no art articulo articulos ley dice".split())
FUERA = {"node_modules", "appdata", "library", "application data", "programdata", "windows", "program files", "program files (x86)", "$recycle.bin", "venv", "__pycache__", "site-packages"}
EXT = {".pdf", ".docx", ".odt", ".txt", ".md", ".csv", ".eml", ".rtf"}
LEE = {".pdf", ".docx", ".odt", ".txt", ".md", ".csv", ".html", ".htm", ".eml", ".rtf", ".json", ".zip"}
estado = {"activo": False, "texto": "", "hechos": 0, "total": 0, "errores": []}
_turno = threading.Lock()


def llano(t): return re.sub(r"[\u0300-\u036f]", "", unicodedata.normalize("NFD", str(t).lower()))


def raiz(w): return re.sub(r"(amiento|imiento|aciones|iciones|acion|icion|mente|ados|adas|idos|idas|es|os|as|s|a|o|e)$", "", w)[:9] if len(w) > 5 else w


class Biblioteca:
    def __init__(self, casa, carpeta=None, externas=()):
        self.externas = list(externas)
        self.casa = Path(casa); self.casa.mkdir(parents=True, exist_ok=True)
        self.raiz = Path(carpeta) if carpeta else self.casa / "Biblioteca"
        for c in CARPETAS: (self.raiz / c).mkdir(parents=True, exist_ok=True)
        with self.con() as c:
            c.executescript("""create table if not exists fuente(id text primary key,tipo text,titulo text,siglas text default '',fecha text default '',nota text default '',ruta text default '',sello text default '',visto real,url text default '');
            create virtual table if not exists trozo using fts5(rotulo,texto,fid unindexed,num unindexed,tokenize='unicode61 remove_diacritics 2');""")

    def con(self):
        c = sqlite3.connect(self.casa / "biblioteca.db", timeout=30); c.row_factory = sqlite3.Row
        return _Cierra(c)

    # ---------- guardar
    def pone(self, f, trozos):
        with self.con() as c:
            c.execute("delete from trozo where fid=?", (f["id"],))
            c.execute("insert or replace into fuente(id,tipo,titulo,siglas,fecha,nota,ruta,sello,visto,url) values(:id,:tipo,:titulo,:siglas,:fecha,:nota,:ruta,:sello,:visto,:url)", {"siglas": "", "fecha": "", "nota": "", "ruta": "", "sello": "", "url": "", "visto": time.time(), **f})
            c.executemany("insert into trozo(rotulo,texto,fid,num) values(?,?,?,?)", [(r, t, f["id"], n) for r, t, n in trozos])

    def quita(self, fid):
        with self.con() as c: c.execute("delete from trozo where fid=?", (fid,)); c.execute("delete from fuente where id=?", (fid,))

    # ---------- BOE
    def pide(self, ruta, json_=False):
        r = urllib.request.Request(BOE + ruta, headers={"Accept": "application/json" if json_ else "application/xml", "User-Agent": "orion-local/1.1 (uso personal)"})
        for i in range(3):
            try:
                with urllib.request.urlopen(r, timeout=90) as x: return json.load(x) if json_ else x.read()
            except urllib.error.HTTPError as e:
                if e.code < 500 or i == 2: raise
            except urllib.error.URLError:
                if i == 2: raise
            time.sleep(2 * (i + 1))

    def norma(self, ref, siglas="", espera="", fuerza=False):
        if not re.fullmatch(r"[A-Z]{2,5}-[A-Za-z]-\d{4}-\d{1,6}", ref): raise ValueError("Referencia no válida. Ejemplo: BOE-A-2015-10565")
        m = self.pide(f"/id/{ref}/metadatos", True).get("data") or {}
        if isinstance(m, list): m = m[0] if m else {}
        m = m.get("metadatos", m); tit = str(m.get("titulo") or "").strip()
        if not tit: raise ValueError("El BOE no devuelve esa norma")
        if espera and espera not in llano(tit): raise ValueError(f"No coincide con lo esperado: {tit[:80]}")
        sello = str(m.get("fecha_actualizacion") or "")
        with self.con() as c: ya = c.execute("select sello,siglas from fuente where id=?", (ref,)).fetchone()
        if ya and sello and ya["sello"] == sello and not fuerza:
            with self.con() as c: c.execute("update fuente set visto=? where id=?", (time.time(), ref))
            return tit, False
        time.sleep(PAUSA); hoy = time.strftime("%Y%m%d"); T = []
        for b in ET.fromstring(self.pide(f"/id/{ref}/texto")).iter("bloque"):
            if b.get("tipo") in ("nota_inicial", "firma") or (b.get("fecha_caducidad") or "9") <= hoy: continue
            V = b.findall("version"); fe = lambda v: v.get("fecha_vigencia") or v.get("fecha_publicacion") or ""
            vig = [v for v in V if fe(v) <= hoy]; fut = [v for v in V if fe(v) > hoy]
            if not vig: continue
            v = max(enumerate(vig), key=lambda x: (fe(x[1]), x[0]))[1]
            L = [" ".join("".join(p.itertext()).split()) for p in v if p.tag != "blockquote"]; L = [x for x in L if x]
            if not L: continue
            rot = (b.get("titulo") or L[0]).strip().rstrip("."); n = re.match(r"art[ií]culo\s+(\d+(?:\s*(?:bis|ter|qu[aá]ter|quinquies|sexies|septies|octies))?)", llano(rot)); num = n[1].replace(" ", "") if n else ""
            if len(L[0]) < 220 and llano(L[0]).startswith("articulo"): rot = L[0].rstrip("."); L = L[1:] or L
            pie = f" [Redacción vigente desde {fecha(fe(v))}]" + "".join(f" [ATENCIÓN: cambia el {fecha(fe(x))}]" for x in fut[:1])
            for i, x in enumerate(corta("\n".join(L))): T.append((rot + (f" ({i+1})" if i else ""), x + pie, num))
        if not T: raise ValueError("La norma no trae texto consolidado")
        s = lambda k: str(m.get(k) or "").upper() == "S"; est = m.get("estado_consolidacion"); est = est.get("texto", "") if isinstance(est, dict) else str(est or "")
        nota = "; ".join(x for x in ["DEROGADA" if s("estatus_derogacion") else "", "ANULADA" if s("estatus_anulacion") else "", "SIN VIGENCIA" if s("vigencia_agotada") else "", "el BOE aún no ha incorporado su última modificación" if "desactual" in llano(est) else ""] if x)
        self.pone({"id": ref, "tipo": "norma", "titulo": tit, "siglas": siglas or (ya["siglas"] if ya else "") or next((b[1] for b in PREDEFINIDAS if b[0] == ref), ""), "fecha": str(m.get("fecha_publicacion") or ""), "nota": nota, "sello": sello, "url": f"https://www.boe.es/buscar/act.php?id={ref}"}, T)
        return tit, True

    def busca_boe(self, q):
        p = [w for w in re.findall(r"[\w/]+", str(q)[:120]) if len(w) > 1 and llano(w) not in ("de", "la", "el", "los", "las", "del", "en", "por", "ley", "and", "or", "not")][:6]
        if not p: return []
        j = json.dumps({"query": {"query_string": {"query": " and ".join("titulo:" + w for w in p) + " and vigencia_agotada:N"}}, "sort": [{"fecha_publicacion": "desc"}]}, ensure_ascii=False)
        d = self.pide("?" + urllib.parse.urlencode({"query": j, "limit": 15}), True).get("data") or []
        return [{"id": x.get("identificador"), "titulo": x.get("titulo"), "ambito": (x.get("ambito") or {}).get("texto", "") if isinstance(x.get("ambito"), dict) else ""} for x in d] if isinstance(d, list) else []

    # ---------- carpetas propias
    def carpetas(self, di=lambda *_: None):
        vistos, nuevos, malos = set(), 0, []
        faltan = [x for x in self.externas if not Path(x).is_dir()]
        F = [f for c in CARPETAS for f in sorted((self.raiz / c).rglob("*")) if f.is_file() and f.suffix.lower() in LEE and not f.name.startswith(("~", "."))]
        dentro = self.raiz.resolve()
        for x in self.externas:
            for d, D, A in os.walk(x):
                D[:] = [] if Path(d).resolve() == dentro else [k for k in sorted(D) if not k.startswith((".", "~", "$")) and k.lower() not in FUERA]
                F += [Path(d) / a for a in sorted(A) if Path(a).suffix.lower() in EXT and not a.startswith(("~", "."))]
                if len(F) > 20000: malos.append("Hay más de 20.000 archivos: elige una carpeta más concreta"); del F[20000:]; break
        with self.con() as c: ya = {r["ruta"]: r["sello"] for r in c.execute("select ruta,sello from fuente where ruta<>'' group by ruta")}
        for i, f in enumerate(F):
            r = str(f.relative_to(self.raiz)) if self.raiz in f.parents else str(f)
            if r in vistos: continue
            try: st = f.stat()
            except OSError: vistos.add(r); continue
            sello = f"{st.st_size}-{st.st_mtime_ns}"; vistos.add(r); di(i, len(F), f.name)
            if ya.get(r) == sello: continue
            try: self.archivo(f, r, sello); nuevos += 1
            except Exception as e: malos.append(f"{f.name}: {str(e)[:120] or type(e).__name__}")
        with self.con() as c: sobran = [r["id"] for r in c.execute("select id,ruta from fuente where ruta<>''") if r["ruta"] not in vistos and not any(r["ruta"].startswith(x.rstrip("/\\") + os.sep) for x in faltan)]
        for x in sobran: self.quita(x)
        return nuevos, len(sobran), malos

    def archivo(self, f, r, sello):
        tipo = CARPETAS.get(Path(r).parts[0], "documento") if not Path(r).is_absolute() else "documento"; ext = f.suffix.lower(); base = {"tipo": tipo, "ruta": r, "sello": sello}
        if ext in (".json", ".zip") and (P := paquete(f)):
            with self.con() as c: viejos = [x["id"] for x in c.execute("select id from fuente where ruta=?", (r,))]
            for x in viejos: self.quita(x)
            for k in P: self.pone({**base, **{c: str(k.get(c) or "") for c in ("titulo", "siglas", "fecha", "nota", "url")}, "tipo": k["tipo"], "id": "p-" + hashlib.sha1((r + str(k.get("id") or k["titulo"])).encode()).hexdigest()[:20]}, k["t"])
            return
        if ext in (".json", ".zip"):
            C = conversaciones(f); V = []
            with self.con() as c: viejos = [x["id"] for x in c.execute("select id from fuente where ruta=?", (r,))]
            for x in viejos: self.quita(x)
            for k in C:
                M = [("Tú" if m.get("sender") == "human" else "Claude", texto_msj(m)) for m in k.get("chat_messages") or []]; t = "\n\n".join(f"{a}: {b}" for a, b in M if b)
                if len(t) < 40: continue
                tit = k.get("name") or t[4:70]; fe = str(k.get("created_at") or "")[:10]
                self.pone({**base, "id": "c-" + hashlib.sha1((r + str(k.get("uuid") or tit)).encode()).hexdigest()[:20], "tipo": "conversacion", "titulo": tit[:200], "fecha": fe.replace("-", "")}, [(tit[:120], x, "") for x in corta(t, 1500)]); V.append(1)
            if not V: raise ValueError("no contiene conversaciones de Claude")
            return
        t = extrae(f)
        if len(t.strip()) < 30: raise ValueError("no tiene texto; si es un PDF escaneado, pásale antes un reconocimiento de texto")
        tit, fe = f.stem.replace("_", " "), ""
        if tipo == "sentencia":
            e = re.search(r"ECLI:ES:[A-Z]+:\d{4}:\w+", t); n = re.search(r"(?:Sentencia|Resoluci[oó]n|N[ºo°]\s*de\s*Resoluci[oó]n)\s*:?\s*(?:n[úu]m\.?\s*|n[ºo°]\s*)?(\d{1,5}/\d{4})", t, re.I)
            o = re.search(r"Tribunal (?:Supremo|Constitucional|Superior de Justicia[^.\n]{0,40})|Audiencia (?:Nacional|Provincial[^.\n]{0,30})|Tribunal de Justicia de la Uni[oó]n Europea|Juzgado[^.\n]{0,50}", t, re.I); d = re.search(r"Fecha(?: de [Rr]esoluci[oó]n)?\s*:?\s*(\d{1,2})/(\d{1,2})/(\d{4})", t)
            j = re.search(r"Roj:\s*([A-Z]{2,6}\s+\d+/\d{4})", t); q = [" ".join(o[0].split())[:70] if o else "", "núm. " + n[1] if n else "", "Roj " + j[1] if j else "", e[0] if e else ""]
            if any(q): tit = ", ".join(x for x in q if x) + (f" ({f.stem[:60]})" if not e else "")
            if d: fe = f"{d[3]}{int(d[2]):02d}{int(d[1]):02d}"
        T = []; rot = ""
        for x in corta(t, 1700):
            h = re.findall(r"(?im)^\s*((?:FUNDAMENTOS? (?:DE DERECHO|JUR[IÍ]DICOS?)|ANTECEDENTES DE HECHO|FALLO|F A L L O|(?:PRIMERO|SEGUNDO|TERCERO|CUARTO|QUINTO|SEXTO|S[EÉ]PTIMO|OCTAVO|NOVENO|D[EÉ]CIMO)\b|Art[ií]culo \d+[^\n]{0,60}))", x)
            T.append((h[0].strip()[:90] if h else rot, x, "")); rot = h[-1].strip()[:90] if h else rot
        self.pone({**base, "id": "a-" + hashlib.sha1(r.encode()).hexdigest()[:20], "titulo": tit[:250], "fecha": fe}, T)

    # ---------- búsqueda
    def busca(self, q, tipo="", n=8):
        q = str(q)[:600]; ll = llano(q); R, vistos = [], set(); sql = "select t.rowid r,t.rotulo,t.texto,t.num,f.id fid,f.tipo,f.titulo,f.siglas,f.fecha,f.nota,f.url,f.visto"
        def mete(x, exacto=False):
            if x["r"] in vistos: return
            vistos.add(x["r"]); R.append({"ref": (x["siglas"] or x["titulo"][:110]) + (", " + x["rotulo"] if x["rotulo"] else ""), "titulo": x["titulo"], "rotulo": x["rotulo"], "texto": x["texto"], "tipo": x["tipo"], "num": x["num"], "nota": x["nota"], "url": x["url"], "fecha": fecha(x["fecha"]), "comprobado": time.strftime("%d/%m/%Y", time.localtime(x["visto"])), "exacto": exacto})
        with self.con() as c:
            N = [r for r in c.execute("select id,siglas,titulo from fuente where tipo='norma'")]; cit = []
            for r in N:
                s = llano(r["siglas"]); nl = re.search(r"\b(\d{1,4}/\d{4})\b", r["titulo"]); nom = next((b[2] for b in PREDEFINIDAS if b[0] == r["id"]), "")
                if (s and re.search(rf"\b{re.escape(s)}\b", re.sub(r"\.(?=[a-z]\b)|(?<=\b[a-z])\.", "", ll))) or (nl and nl[1] in ll) or (nom and nom in ll): cit.append(r["id"])
            nums = [x.replace(" ", "") for x in re.findall(r"\bart(?:iculos?|s?\.?)\s*(\d+(?:\s*(?:bis|ter|quater|quinquies|sexies|septies|octies)\b)?)", ll)]
            if tipo in ("", "norma"):
                for a in nums[:5]:
                    for x in c.execute(f"{sql} from trozo t join fuente f on f.id=t.fid where t.num=? {'and f.id in (' + ','.join('?' * len(cit)) + ')' if cit else ''} limit ?", (a, *cit, 6 if cit else 3)): mete(x, bool(cit))
            P = []
            for w in re.findall(r"[a-z0-9ñ]{3,}", ll):
                if w not in VACIAS and w not in P: P.append(w)
            if P:
                g = " OR ".join(f'"{raiz(w)}"*' if len(raiz(w)) > 3 else f'"{w}"' for w in P[:18])
                L = c.execute(f"{sql},bm25(trozo,3.0,1.0) k from trozo t join fuente f on f.id=t.fid where trozo match ? {'and f.tipo=?' if tipo else ''} order by k limit 60", (g, *([tipo] if tipo else []))).fetchall()
                # premia que aparezcan juntas más palabras de la pregunta y la norma citada; relega lo derogado
                def nota(x):
                    t = llano(x["rotulo"] + " " + x["texto"] + " " + x["titulo"]); hay = sum(1 for w in P[:18] if raiz(w) in t) / len(P[:18]); return x["k"] * (.35 + hay) * (1.6 if x["fid"] in cit else 1) * (.4 if "DEROGADA" in x["nota"] or "SIN VIG" in x["nota"] else 1) * (.7 if x["tipo"] == "conversacion" else 1)
                for x in sorted(L, key=nota): mete(x)
        # variedad: como mucho cuatro fragmentos de la misma fuente, salvo los pedidos por su número
        S, cu = [], {}
        for x in R:
            cu[x["titulo"]] = cu.get(x["titulo"], 0) + 1
            if x["exacto"] or cu[x["titulo"]] <= 4: S.append(x)
        return S[:n]

    def resumen(self):
        with self.con() as c:
            F = [dict(r) for r in c.execute("select f.id,f.tipo,f.titulo,f.siglas,f.nota,f.visto,f.ruta from fuente f order by f.tipo,f.titulo")]
        for f in F: f["visto"] = time.strftime("%d/%m/%Y", time.localtime(f["visto"]))
        cu = {}
        for f in F: cu[f["tipo"]] = cu.get(f["tipo"], 0) + 1
        return {"cuenta": cu, "normas": [f for f in F if f["tipo"] == "norma" and not f["ruta"]], "propios": [f for f in F if f["ruta"] and f["tipo"] != "conversacion"][:300], "carpeta": str(self.raiz), "externas": self.externas, "trabajo": dict(estado)}

    def anade(self, ruta, quita=False):
        """Carpeta del ordenador que se lee donde está, sin copiarla ni modificarla."""
        if quita: self.externas = [x for x in self.externas if x != ruta]; return self.externas
        p = Path(str(ruta).strip().strip('"')).expanduser()
        if not p.is_absolute() or not p.is_dir(): raise ValueError("No encuentro esa carpeta. Escribe la ruta completa")
        p = p.resolve()
        if p.parent == p: raise ValueError("Es el disco entero. Elige una carpeta concreta")
        if p == self.casa.resolve() or self.casa.resolve() in p.parents: raise ValueError("Esa carpeta ya es de ORION")
        if str(p) not in self.externas: self.externas = (self.externas + [str(p)])[:20]
        return self.externas

    def nodos(self, n=300):
        """Lo justo para dibujar la red: título, ruta y comienzo de cada archivo propio."""
        with self.con() as c:
            F = [dict(r) for r in c.execute("select id,titulo,tipo,ruta from fuente where ruta<>'' order by visto desc limit ?", (n,))]
            T = {r["fid"]: r["t"] for r in c.execute("select fid,substr(texto,1,500) t from trozo where rowid in (select min(rowid) from trozo group by fid)")}
        return [{**f, "texto": T.get(f["id"], "")} for f in F]

    # ---------- trabajos largos
    def lanza(self, que, refs=None):
        if not _turno.acquire(blocking=False): raise ValueError("Ya hay una actualización en marcha")
        estado.update(activo=True, texto="Empezando", hechos=0, total=0, errores=[])
        def f():
            E = estado; bien = camb = 0
            try:
                if que == "carpetas":
                    def di(i, n, t): E.update(hechos=i, total=n, texto=t)
                    n, q, m = self.carpetas(di); E["errores"] = m[:20]; E["texto"] = f"{n} archivos incorporados" + (f", {q} retirados" if q else "") + (f", {len(m)} sin leer" if m else "")
                else:
                    if que in ("basicas", "mercantil", "deporte", "predefinidas"): L = {"basicas": BASICAS, "mercantil": MERCANTIL, "deporte": DEPORTE, "predefinidas": PREDEFINIDAS}[que]
                    elif que == "todas":
                        with self.con() as c: L = [(r["id"], r["siglas"], "") for r in c.execute("select id,siglas from fuente where tipo='norma' and ruta=''")]
                    else: L = [(r, "", "") for r in (refs or [])[:30]]
                    E["total"] = len(L); seguidos = 0
                    for i, (r, s, k) in enumerate(L):
                        E.update(hechos=i, texto=f"Descargando {s or r}")
                        try: _, n = self.norma(r, s, k); bien += 1; camb += n; seguidos = 0
                        except Exception as e:
                            E["errores"].append(f"{s or r}: {str(getattr(e, 'reason', e))[:120]}"); seguidos = seguidos + 1 if isinstance(e, urllib.error.URLError) and not (isinstance(e, urllib.error.HTTPError) and e.code < 500) else 0
                            if seguidos >= 3: raise RuntimeError("El BOE no responde. Prueba más tarde")
                        time.sleep(PAUSA)
                    E["texto"] = f"{bien} normas comprobadas, {camb} descargadas o cambiadas"
                E["hechos"] = E["total"]
            except Exception as e: E["texto"] = "No se ha completado: " + str(e)[:160]
            finally: E["activo"] = False; _turno.release()
        threading.Thread(target=f, daemon=True).start()


class _Cierra:
    """Conexión que confirma y se cierra al salir del bloque."""
    def __init__(self, c): self.c = c
    def __enter__(self): return self.c
    def __exit__(self, t, *_):
        try: self.c.rollback() if t else self.c.commit()
        finally: self.c.close()


def fecha(f): f = str(f or ""); return f"{f[6:8]}/{f[4:6]}/{f[:4]}" if re.fullmatch(r"\d{8}", f) else f


def corta(t, n=2200):
    """Parte por párrafos sin romper frases; ningún trozo pasa de n."""
    o, a = [], ""
    for p in re.split(r"\n+", t):
        p = p.strip()
        while len(p) > n:
            k = max(p.rfind(". ", 0, n), p.rfind("; ", 0, n)); k = k + 1 if k > n // 3 else n
            if a: o.append(a); a = ""
            o.append(p[:k]); p = p[k:].strip()
        if a and len(a) + len(p) > n: o.append(a); a = ""
        a = (a + "\n" + p).strip()
    return o + [a] if a else o


def html_llano(t): return html.unescape(re.sub(r"[ \t]+", " ", re.sub(r"<[^>]+>", " ", re.sub(r"(?i)<(br|/p|/div|/li|/h\d|/tr)[^>]*>", "\n", re.sub(r"(?is)<(script|style|head)\b.*?</\1>", " ", t)))))


def suelta(f):
    b = f.read_bytes()
    for e in ("utf-8-sig", "cp1252"):
        try: return b.decode(e)
        except UnicodeDecodeError: pass
    return b.decode("latin-1")


def extrae(f):
    e = f.suffix.lower()
    if f.stat().st_size > 200_000_000: raise ValueError("supera 200 MB")
    if e == ".pdf":
        try: from pypdf import PdfReader
        except ImportError: raise ValueError("falta el lector de PDF: borra la carpeta .orion/venv y abre ORION otra vez")
        r = PdfReader(str(f))
        if r.is_encrypted and not r.decrypt(""): raise ValueError("el PDF tiene contraseña")
        t = "\n".join(p.extract_text() or "" for p in r.pages); return re.sub(r"(\w)-\n(\w)", r"\1\2", t)
    if e in (".docx", ".odt"):
        with zipfile.ZipFile(f) as z:
            x = z.getinfo("word/document.xml" if e == ".docx" else "content.xml")
            if x.file_size > 150_000_000: raise ValueError("demasiado grande")
            r = ET.fromstring(z.read(x))
        o = []
        for p in r.iter():
            k = p.tag.rsplit("}", 1)[-1]
            if k in ("p", "h"): o.append("".join((n.text or "") if n.tag.rsplit("}", 1)[-1] == "t" else "\t" if n.tag.rsplit("}", 1)[-1] == "tab" else "" for n in p.iter()) if e == ".docx" else "".join(p.itertext()))
        return "\n".join(o)
    if e == ".eml":
        m = email.message_from_bytes(f.read_bytes(), policy=email.policy.default); b = m.get_body(("plain", "html")); t = b.get_content() if b else ""
        return "\n".join(f"{k}: {m.get(k)}" for k in ("Date", "From", "To", "Subject") if m.get(k)) + "\n\n" + (html_llano(t) if b is not None and b.get_content_type() == "text/html" else t)
    t = suelta(f)
    if e in (".html", ".htm"): return html_llano(t)
    if e == ".rtf": t = re.sub(r"\\'([0-9a-f]{2})", lambda m: bytes.fromhex(m[1]).decode("cp1252", "ignore"), t); t = re.sub(r"\\par[d]?\b ?", "\n", t); return re.sub(r"[{}]", "", re.sub(r"\\[a-z]+-?\d* ?", "", re.sub(r"\{\\\*[^{}]*\}", "", t)))
    return t


def paquete(f):
    """Paquete de fuentes con el formato común de ORION. Devuelve None si el archivo es otra cosa."""
    try:
        if f.stat().st_size > 200_000_000: return None
        if f.suffix.lower() == ".zip":
            with zipfile.ZipFile(f) as z:
                n = next((x for x in z.infolist() if x.filename.endswith("biblioteca.json")), None)
                if not n or n.file_size > 300_000_000: return None
                j = json.loads(z.read(n))
        else: j = json.loads(suelta(f))
    except (ValueError, zipfile.BadZipFile): return None
    if not isinstance(j, dict) or j.get("orion_biblioteca") != 1: return None
    o = []
    for k in j.get("fuentes") or []:
        T = [(str(x[0])[:300], str(x[1])[:6000], str(x[2]) if len(x) > 2 else "") for x in k.get("t") or [] if len(x) > 1 and str(x[1]).strip()]
        if k.get("titulo") and T: o.append({**k, "tipo": k.get("tipo") if k.get("tipo") in ("norma", "sentencia", "documento") else "documento", "t": T})
    if not o: raise ValueError("el paquete no contiene fuentes")
    return o


def conversaciones(f):
    if f.suffix.lower() == ".zip":
        with zipfile.ZipFile(f) as z:
            n = next((x for x in z.infolist() if x.filename.rsplit("/", 1)[-1] == "conversations.json"), None)
            if not n: raise ValueError("el zip no lleva conversations.json")
            if n.file_size > 1_500_000_000: raise ValueError("demasiado grande")
            j = json.loads(z.read(n))
    else: j = json.loads(suelta(f))
    return [x for x in (j if isinstance(j, list) else [j]) if isinstance(x, dict) and x.get("chat_messages")]


def texto_msj(m):
    t = "\n".join(b.get("text") or "" for b in m.get("content") or [] if isinstance(b, dict) and b.get("type") == "text").strip() or str(m.get("text") or "").strip()
    return t
