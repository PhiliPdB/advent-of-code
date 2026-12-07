#! /usr/bin/env nix-shell
#! nix-shell -i python -p "python3.withPackages(ps: [ ps.z3-solver ])"
import z3

s = z3.Solver()
v = {}

def var(name):
    return (
        v.setdefault(name + "_x", z3.Real(name + "_x")),
        v.setdefault(name + "_y", z3.Real(name + "_y"))
    )

for line in open("input.txt"):
    match line.split():
        case [a, "is", "at", coord]:
            x, y = tuple(map(int, coord.split(",")))
            vx, vy = var(a)

            s.add(vx == x)
            s.add(vy == y)
        case [a, "is", dist, "from", b]:
            ax, ay = var(a)
            bx, by = var(b)
            dx, dy = tuple(map(int, dist.split(",")))

            s.add(ax == bx + dx)
            s.add(ay == by + dy)
        case [a, "is", "between", b, "and", c]:
            ax, ay = var(a)
            bx, by = var(b)
            cx, cy = var(c)

            s.add(ax == (bx + cx) / 2)
            s.add(ay == (by + cy) / 2)

s.check()
m = s.model()

print(f"[Part 1] SHOVEL: {m[v['SHOVEL_x']]},{m[v['SHOVEL_y']]}")
print(f"[Part 2] X: {m[v['X_x']]},{m[v['X_y']]}")

