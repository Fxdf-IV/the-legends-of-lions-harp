// Virote da Besta Leve: haste curta e grossa, ponta de aço, empenas de couro escuro e ar rasgado.
import { fit, sparkle, WHITE } from "../../core/index.js";
import { trail } from "./_shadow_trail.js";

export const meta = {
  name: "Konan bolt", desc: "A stubby crossbow bolt with a steel point and dark fletching, tearing a streak of cold air.",
  tags: ["projectile", "bolt", "crossbow", "directional", "loop"],
  size: [112, 32], origin: [94, 16], duration: 0.6, loop: true, fps: 30, bg: "ground",
  options: { palette: ["#0D0F12", "#1E232A", "#3A4452", "#59616B", "#9BA3AF", "#CDD4DE", "#EEF3F8", "#FFFFFF"], wood: ["#181515", "#3B2A20", "#6B4A32", "#9A7450"], seed: 6 },
};
const BODY = [
  "ooooo...................",
  "oAAAAo...........oooo...",
  "oaAAAAooooooooooooLLLoo.",
  "nkkkkkWWwwwwwwwwwbSSSSSX",
  "oaCCCCoooooooooooosDDoo.",
  "oCCCCo...........oooo...",
  "ooooo...................",
];
export function draw(p, t, o) {
  const C = fit(o.palette, 8), W = fit(o.wood, 4), D = meta.duration, ph = t / D;
  trail(p, t, { C, D, len: 74, seed: o.seed, left: -meta.origin[0] + 2 });
  p.sprite(BODY, { o: C[0], A: C[3], a: C[2], C: C[2], n: W[0], k: W[1], w: W[2], W: W[3], b: W[0], S: C[5], L: C[7], D: C[4], s: C[3], X: WHITE }, -23, -3);
  const g = (ph * 2) % 1;
  if (g < 0.3) sparkle(p, -3, 0.5, 2 + Math.round(2 * Math.sin((g / 0.3) * Math.PI)), WHITE, C[5], 0.4);
}
