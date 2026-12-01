#!/usr/bin/env python3
"""Размеры окон воркспейса: строки «window-id width height» (пиксели, из Accessibility).

    aerospace-geom.py <workspace>              # вывести размеры
    aerospace-geom.py <workspace> --apply FILE # подогнать окна к размерам из FILE (resize AeroSpace)

В AeroSpace размеров окон нет, поэтому они читаются через System Events (нужен доступ
Accessibility у терминала/AeroSpace). Окно сопоставляется по pid и заголовку; если у приложения
одно окно — только по pid.
"""
import json, subprocess, sys, time

AS = "/opt/homebrew/bin/aerospace"

def run(*a):
    return subprocess.run(a, capture_output=True, text=True).stdout

def windows(ws):
    out = []
    for line in run(AS, "list-windows", "--workspace", ws, "--format",
                    "%{window-id}\t%{app-pid}\t%{window-title}").splitlines():
        i, pid, title = (line.split("\t") + [""])[:3]
        out.append((i, int(pid), title))
    return out

def ax_sizes(pids):
    js = ("var se=Application('System Events');var o=[];%s.forEach(function(p){"
          "se.processes.whose({unixId:p})[0].windows().forEach(function(w){"
          "var s=w.size(),q=w.position();o.push({pid:p,title:w.title()||'',w:s[0],h:s[1],x:q[0],y:q[1]})})});JSON.stringify(o)") % json.dumps(pids)
    try:
        return json.loads(run("osascript", "-l", "JavaScript", "-e", js))
    except ValueError:
        return []

def sizes(ws):
    wins = windows(ws)
    ax = ax_sizes(sorted({p for _, p, _ in wins}))
    res = {}
    for i, pid, title in wins:
        c = [a for a in ax if a["pid"] == pid]
        if len(c) > 1:
            c = [a for a in c if a["title"] == title] or c
        if c:
            res[i] = (c[0]["w"], c[0]["h"], c[0]["x"], c[0]["y"])
    return res

def rebuild(ws, tree_file, geom_file):
    """Собрать дерево заново по снимку: порядок и вложенность берутся из позиций окон."""
    lines = open(tree_file).read().splitlines()
    root = lines[0].split()[1]
    pl = dict(l.split()[:2] for l in lines[1:] if l.strip())
    pos = {l.split()[0]: (int(l.split()[3]), int(l.split()[4])) for l in open(geom_file) if len(l.split()) >= 5}
    ax = 0 if root.startswith("h") else 1  # ось корня: x для ряда, y для колонки
    ids = [i for i in pl if i in pos]
    if len(ids) != len(pl):
        return
    # вложенные окна с одним layout родителя — одна группа
    groups = {}
    for i in ids:
        groups.setdefault(pl[i] if pl[i] != root else "solo:" + i, []).append(i)
    def slot(g):  # позиция слота в корне; при равенстве вложенные группы раньше одиночных окон
        return (min(pos[i][ax] for i in g), 0 if len(g) > 1 else 1)
    order = []
    for key, g in sorted(groups.items(), key=lambda kv: slot(kv[1])):
        inner = 1 if key.startswith("v") else 0  # внутри вертикальной колонки порядок по y
        order.append(sorted(g, key=lambda i: pos[i][inner]))
    flat = [i for g in order for i in g]
    # минимум шагов: дерево сплющиваем только если оно не плоское, окна двигаем только те,
    # что стоят не на своём месте (move на соседа), без выноса на другой воркспейс
    if any(l != root for l in run(AS, "list-windows", "--workspace", ws, "--format",
                                  "%{window-parent-container-layout}").split()):
        run(AS, "flatten-workspace-tree", "--workspace", ws)
    run(AS, "layout", "--window-id", flat[0], root)
    now = sizes(ws)
    cur = sorted(flat, key=lambda i: now[i][2 + ax] if i in now else pos[i][ax])
    for k, w in enumerate(flat):
        for _ in range(cur.index(w) - k):
            run(AS, "move", "--window-id", w, "left" if ax == 0 else "up")
        cur.remove(w)
        cur.insert(k, w)
    d = "right" if root.startswith("h") else "down"
    for g in order:
        for _ in g[1:]:
            run(AS, "focus", "--window-id", g[0]); run(AS, "join-with", d)
        if len(g) > 1:
            run(AS, "layout", "--window-id", g[0], pl[g[0]])

def main():
    ws = sys.argv[1]
    if len(sys.argv) > 3 and sys.argv[2] == "--apply":
        want = {l.split()[0]: (int(float(l.split()[1])), int(float(l.split()[2])))
                for l in open(sys.argv[3]) if l.strip()}
        if "--tree" in sys.argv:
            rebuild(ws, sys.argv[sys.argv.index("--tree") + 1], sys.argv[3])
        # размеры соседей влияют друг на друга: два прохода
        for _ in range(2):
            time.sleep(0.3)
            cur = sizes(ws)
            todo = [(i, dim, d) for i, (w, h) in want.items() if i in cur
                    for dim, d in (("width", w - cur[i][0]), ("height", h - cur[i][1])) if abs(d) > 3]
            if not todo:  # уже на месте — второй проход не нужен
                break
            for i, dim, d in todo:
                run(AS, "resize", "--window-id", i, dim, "%+d" % d)
        return
    for i, (w, h, x, y) in sizes(ws).items():
        print(i, int(w), int(h), int(x), int(y))

main()
