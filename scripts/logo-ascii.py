# Rasterise the K mark into fastfetch ASCII: $1 = K (bone), $2 = half-sun (ember).
def inpoly(x, y, p):
    c = False
    for i in range(len(p)):
        (x1, y1), (x2, y2) = p[i], p[i-1]
        if (y1 > y) != (y2 > y) and x < (x2-x1)*(y-y1)/(y2-y1)+x1: c = not c
    return c
bar = [(10,8),(19,8),(19,56),(10,56)]
up = [(19,29.5),(42.5,8),(55,8),(27.5,32.5)]
lo = [(27.5,31.5),(55,56),(42.5,56),(19,34.5)]
def what(x, y):
    if (x-45)**2+(y-32)**2 <= 64 and y <= 32: return 2
    return 1 if inpoly(x,y,bar) or inpoly(x,y,up) or inpoly(x,y,lo) else 0
rows, cols = 22, 42
out = []
for r in range(rows):
    line, cur = "", 0
    for c in range(cols):
        # 3x3 supersample, cell filled when most samples hit
        hits = [what(10+(c+(i+.5)/3)*45/cols, 8+(r+(j+.5)/3)*48/rows) for i in range(3) for j in range(3)]
        k = max((1,2), key=hits.count) if hits.count(0) < 5 else 0
        if k and k != cur: line += "$%d" % k; cur = k
        line += "#" if k else " "
    out.append(line.rstrip())
print("\n".join(out))
