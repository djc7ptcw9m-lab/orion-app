#!/usr/bin/env python3
"""Prepara la biblioteca pública: legislación consolidada del BOE en el formato común de ORION.

    python3 normativa/prepara.py salida/     descarga lo que falte o haya cambiado

Solo entra lo que está en fuentes.json. Cada norma se comprueba contra su título oficial."""
import json, sys, tempfile, time
from pathlib import Path

A = Path(__file__).resolve().parent
for d in (A.parent / "pc", A): sys.path.insert(0, str(d))
import biblioteca as B

sal = Path(sys.argv[1] if len(sys.argv) > 1 else A / "salida"); (sal / "fuentes").mkdir(parents=True, exist_ok=True)
fx = A / "fuentes.json"; extra = json.loads(fx.read_text("utf-8")).get("boe", []) if fx.exists() else []
L = B.PREDEFINIDAS + [(x["ref"], x.get("siglas", ""), B.llano(x.get("titulo_contiene", ""))) for x in extra]
antes = {x["id"]: x for x in json.loads((sal / "indice.json").read_text("utf-8"))["fuentes"]} if (sal / "indice.json").exists() else {}
nuevas, malas, ind = [], [], dict(antes)
with tempfile.TemporaryDirectory() as t:
    b = B.Biblioteca(t)
    for ref, sig, k in L:
        f = sal / "fuentes" / f"{ref}.json"
        if ref in antes and f.exists():
            with b.con() as c: c.execute("insert or replace into fuente(id,tipo,titulo,siglas,sello,visto) values(?,?,?,?,?,?)", (ref, "norma", antes[ref]["titulo"], sig, antes[ref]["sello"], time.time()))
        try: _, cambia = b.norma(ref, sig, k)
        except Exception as e: malas.append(f"{sig or ref} ({ref}): {str(getattr(e, 'reason', e))[:140]}"); continue
        finally: time.sleep(B.PAUSA)
        if not cambia: continue
        with b.con() as c:
            d = dict(c.execute("select id,tipo,titulo,siglas,fecha,nota,sello,url from fuente where id=?", (ref,)).fetchone()); T = [list(x) for x in c.execute("select rotulo,texto,num from trozo where fid=? order by rowid", (ref,))]
        d["url"] = d["url"] or f"https://www.boe.es/buscar/act.php?id={ref}"
        f.write_text(json.dumps({**d, "t": T}, ensure_ascii=False, separators=(",", ":")), "utf-8")
        ind[ref] = {k: d[k] for k in ("id", "siglas", "titulo", "sello", "nota")} | {"n": len(T)}; nuevas.append(sig or ref)
if not ind: sys.exit("No se ha descargado ninguna norma: " + "; ".join(malas[:3]))
if nuevas or not (sal / "indice.json").exists():
    (sal / "indice.json").write_text(json.dumps({"orion_biblioteca": 1, "fecha": time.strftime("%Y-%m-%d"), "fuentes": sorted(ind.values(), key=lambda x: x["id"])}, ensure_ascii=False, indent=1), "utf-8")
print(f"{len(ind)} normas en la biblioteca. Nuevas o modificadas: {', '.join(nuevas) or 'ninguna'}.")
if malas: print("Sin comprobar:\n- " + "\n- ".join(malas))
