#!/usr/bin/env python3
"""Ayudante de serie-integrado.sh: convierte las mediciones crudas en una fila y en la tabla final.

  serie_resumen.py fila  <resumen.json> <stats.csv> <vmstat.txt> <grupo> <vus> <testid>   -> imprime una fila JSON
  serie_resumen.py tabla <filas.jsonl> <entorno.txt> <salida.md>                          -> escribe la tabla en Markdown

Todo sale de archivos que escribieron k6, `docker stats` y `vmstat`: no se transcribe nada a mano.
Solo biblioteca estandar (corre en cualquier Ubuntu con python3).
"""
import json
import statistics
import sys

UNIDADES = {"B": 1, "KB": 1e3, "MB": 1e6, "GB": 1e9, "KIB": 1024, "MIB": 1024**2, "GIB": 1024**3}


def a_bytes(texto):
    texto = texto.strip().upper().replace(" ", "")
    for suf in sorted(UNIDADES, key=len, reverse=True):
        if texto.endswith(suf):
            return float(texto[: -len(suf)]) * UNIDADES[suf]
    return 0.0


def clasificar(nombre):
    if nombre.startswith("integrado-"):
        return "stack"
    if nombre == "simular":
        return "otro"  # contenedor de otra persona que comparte el servidor
    return "k6"  # `docker run --rm` de k6: nombre aleatorio


def leer_stats(ruta):
    """-> {muestra: {nombre: (cpu%, bytes)}}"""
    muestras = {}
    with open(ruta, encoding="utf-8") as f:
        for linea in f:
            partes = linea.rstrip("\n").split(",", 3)
            if len(partes) != 4:
                continue
            i, nombre, cpu, mem = partes
            try:
                cpu_v = float(cpu.strip().rstrip("%"))
                mem_v = a_bytes(mem.split("/")[0])
            except ValueError:
                continue
            muestras.setdefault(int(i), {})[nombre] = (cpu_v, mem_v)
    return muestras


def med_pico(valores):
    if not valores:
        return None, None
    return statistics.median(valores), max(valores)


def leer_vmstat(ruta):
    """CPU ocupada del servidor = 100 - idle, por muestra (se descarta la 1ra: es el promedio desde el arranque)."""
    ocupada = []
    try:
        with open(ruta, encoding="utf-8") as f:
            lineas = [l.split() for l in f if l.strip()]
    except FileNotFoundError:
        return ocupada
    if len(lineas) < 3 or "id" not in lineas[1]:
        return ocupada
    idx = lineas[1].index("id")
    for campos in lineas[3:]:
        try:
            ocupada.append(100 - float(campos[idx]))
        except (ValueError, IndexError):
            pass
    return ocupada


def fila(resumen, stats, vmstat, grupo, vus, testid):
    with open(resumen, encoding="utf-8") as f:
        m = json.load(f)["metrics"]
    dur = m["http_req_duration"]
    fallidas = m["http_req_failed"].get("passes", 0)
    reqs = m["http_reqs"]
    muestras = leer_stats(stats)

    por_grupo = {"stack": [], "k6": []}
    cpu_max_cont, mem_max_cont = {}, {}
    for _, conts in sorted(muestras.items()):
        suma = {"stack": [0.0, 0.0], "k6": [0.0, 0.0]}
        for nombre, (cpu, mem) in conts.items():
            g = clasificar(nombre)
            if g in suma:
                suma[g][0] += cpu
                suma[g][1] += mem
            if g == "stack":
                cpu_max_cont[nombre] = max(cpu_max_cont.get(nombre, 0), cpu)
                mem_max_cont[nombre] = max(mem_max_cont.get(nombre, 0), mem)
        for g in por_grupo:
            por_grupo[g].append(suma[g])

    cpu_stack = med_pico([s[0] for s in por_grupo["stack"]])
    mem_stack = med_pico([s[1] / 1e9 for s in por_grupo["stack"]])
    cpu_k6 = med_pico([s[0] for s in por_grupo["k6"] if s[0] > 0])
    cpu_srv = med_pico(leer_vmstat(vmstat))
    top_cpu = sorted(cpu_max_cont.items(), key=lambda kv: -kv[1])[:3]
    top_mem = sorted(mem_max_cont.items(), key=lambda kv: -kv[1])[:3]

    return {
        "grupo": grupo, "vus": int(vus), "testid": testid,
        "p50": dur["med"], "p95": dur["p(95)"], "p99": dur.get("p(99)"),
        "reqs_s": reqs["rate"], "reqs": reqs["count"],
        "err_pct": 100 * m["http_req_failed"]["value"], "fallidas": fallidas,
        "iteraciones": m["iterations"]["count"],
        "completados": m.get("m6_viajes_completados", {}).get("count"),
        "cancelados": m.get("m6_viajes_cancelados", {}).get("count"),
        "cpu_stack": cpu_stack, "mem_stack_gb": mem_stack,
        "cpu_k6": cpu_k6, "cpu_srv": cpu_srv,
        "top_cpu": [(n.replace("integrado-", "").rsplit("-", 1)[0], round(v)) for n, v in top_cpu],
        "top_mem": [(n.replace("integrado-", "").rsplit("-", 1)[0], round(v / 1e6)) for n, v in top_mem],
        "muestras": len(muestras),
    }


def fmt_t(ms):
    if ms is None:
        return "n/d"
    return (f"{ms / 1000:.2f} s" if ms >= 1000 else f"{ms:.0f} ms").replace(".", ",")


def fmt_n(v, dec=1):
    return "n/d" if v is None else f"{v:.{dec}f}".replace(".", ",")


def fmt_mp(par, dec=0, suf=""):
    med, pico = par
    if med is None:
        return "n/d"
    return f"{fmt_n(med, dec)} / {fmt_n(pico, dec)}{suf}"


def tabla(filas_jsonl, entorno, salida):
    filas = [json.loads(l) for l in open(filas_jsonl, encoding="utf-8") if l.strip()]
    env = open(entorno, encoding="utf-8").read().strip()
    out = ["# Comparativa de carga: entorno integrado en servidor propio", "",
           "Generada por `k6/serie-integrado.sh` a partir de los archivos que escribieron k6, `docker stats` y `vmstat`. "
           "No se transcribió nada a mano.", "",
           "**Cómo leerla:** CPU de stack y de k6 son la suma de `docker stats` (100 % = 1 núcleo). "
           "CPU del servidor es el porcentaje total de la máquina (`vmstat`). Memoria: suma de los contenedores del stack. "
           "El generador de carga (k6) corre en el mismo servidor.", "",
           "| Grupo | VUs | p50 | p95 | p99 | req/s | % errores | CPU stack (med/pico, núcleos %) | Mem stack (med/pico, GB) | CPU k6 (med/pico) | CPU servidor (med/pico, %) | Notas |",
           "|---|---:|---:|---:|---:|---:|---:|---|---|---|---|---|"]
    for r in filas:
        notas = f"{r['fallidas']} requests fallidas; {r['completados']} viajes completados"
        if r["top_cpu"]:
            notas += "; más CPU: " + ", ".join(f"{n} {v} %" for n, v in r["top_cpu"][:2])
        out.append(
            f"| {r['grupo'].replace('grupo', 'G')} | {r['vus']} | {fmt_t(r['p50'])} | {fmt_t(r['p95'])} | {fmt_t(r['p99'])} | "
            f"{fmt_n(r['reqs_s'])} | {fmt_n(r['err_pct'], 2)} % | {fmt_mp(r['cpu_stack'])} | {fmt_mp(r['mem_stack_gb'], 1)} | "
            f"{fmt_mp(r['cpu_k6'])} | {fmt_mp(r['cpu_srv'])} | {notas} |")
    out += ["", "## Entorno", "", "```", env, "```", "",
            "## Lectura", "", "_Pendiente: la interpretación la escribe el equipo mirando la tabla y las capturas._", ""]
    open(salida, "w", encoding="utf-8").write("\n".join(out))


if __name__ == "__main__":
    modo = sys.argv[1] if len(sys.argv) > 1 else ""
    if modo == "fila" and len(sys.argv) == 8:
        print(json.dumps(fila(*sys.argv[2:8])))
    elif modo == "tabla" and len(sys.argv) == 5:
        tabla(*sys.argv[2:5])
    else:
        sys.exit(__doc__)
