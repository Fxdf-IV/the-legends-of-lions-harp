// Faca de arremesso da Konan: gira no próprio eixo (o gume pisca) e arrasta um fio de sombra.
import { fit, sparkle, WHITE } from "../../core/index.js";
import { trail } from "./_shadow_trail.js";

export const meta = {
  name: "Konan knife", desc: "A slim throwing knife spinning on its long axis, its edge flashing, dragging a thread of shadow.",
  tags: ["projectile", "knife", "shadow", "directional", "loop"],
  size: [96, 32], origin: [78, 16], duration: 0.6, loop: true, fps: 30, bg: "ground",
  options: { palette: ["#0D0F12", "#1E232A", "#3A4452", "#59616B", "#9BA3AF", "#CDD4DE", "#EEF3F8", "#FFFFFF"], seed: 4 },
};
const POSES = [
  ["..........oooooo...", "ooooooo.ooLLLLLLoo.", "gkGkGkooSSSSSSSSSSW", "ooooooo.ooDDDDDDoo.", "..........oooooo..."],
  ["...................", "ooooooo.ooooooooo..", "gkGkGkooLLLLLLLLLSW", "ooooooo.ooooooooo..", "..................."],
  ["..........oooooo...", "ooooooo.ooDDDDDDoo.", "gkGkGkooSSSSSSSSSSW", "ooooooo.ooLLLLLLoo.", "..........oooooo..."],
];
export function draw(p, t, o) {
  const C = fit(o.palette, 8), D = meta.duration, ph = t / D;
  trail(p, t, { C, D, len: 58, seed: o.seed, left: -meta.origin[0] + 2 });
  const i = Math.floor(ph * 9 + 1e-6) % 3;
  p.sprite(POSES[i], { o: C[0], g: C[2], k: C[1], G: C[3], S: C[5], L: C[7], D: C[4], W: WHITE }, -16, -2);
  if (i === 1) sparkle(p, -2, 0.5, 3, WHITE, C[5], 0.55);
}
