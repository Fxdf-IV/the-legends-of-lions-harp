// Rastro de sombra comum aos projéteis da Konan: fio de ar que esmaece + halo frio.
import { TAU } from "../../core/index.js";
import { beat } from "./_lib.js";

export function trail(p, t, { C, D, len, seed, left }) {
  const ph = t / D;
  // véu suave: mais denso atrás do corpo, desfazendo em ondas
  p.each(left, -6, 0, 7, (x, y, sx, sy) => {
    const u = -x / len;
    if (u < 0 || u > 1) return;
    const mid = 0.5 + Math.sin(x * 0.16 + ph * TAU * 2) * u * 1.6, w = 0.8 + 3.4 * Math.sin(Math.min(1, u * 1.25) * Math.PI * 0.8), v = Math.abs(y - mid) / w;
    if (v > 1) return;
    const a = (1 - v * v) * Math.pow(1 - u, 1.15) * (0.72 + 0.12 * Math.sin(x * 0.5 + ph * TAU * 3));
    if (a > 0.02) p.blendPx(sx, sy, v < 0.35 ? C[5] : v < 0.7 ? C[4] : C[3], a);
  });
  // fiapos soltos que ficam para trás
  beat(t, D, 8, seed, (r) => r.range(0.2, 0.32), (age, life, r) => {
    const k = age / life, x = -len * 0.35 - age * r.range(110, 170), y = 0.5 + r.sign() * (1 + k * r.range(2, 4)), n = r.range(4, 9) * (1 - k * 0.5);
    if (x - n < left) return;
    p.line(x, y, x - n, y, C[6], (u) => (1 - k) * (1 - u) * 0.75);
  });
  p.glowLine(-2, 0.5, -len * 0.7, 0.5, 7, C[4], 0.35);
  p.glow(-4, 0.5, 11, C[5], 0.4);
}
