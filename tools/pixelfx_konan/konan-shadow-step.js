// Passo de Sombra: o vulto se desfaz em fumaça escura, esticado na direção da arrancada.
import { Rng, fit } from "../../core/index.js";
import { Smoke, cloud } from "./_lib.js";

export const meta = {
  name: "Konan shadow step", desc: "A body's worth of dark smoke is torn along the dash, billows and thins away.",
  tags: ["shadow", "dash", "teleport", "smoke", "directional"],
  size: [168, 88], origin: [54, 72], duration: 1.1, loop: false, fps: 30, bg: "ground",
  options: { palette: ["#07090C", "#121519", "#1E232A", "#2E353F", "#59616B", "#9BA3AF", "#CDD4DE", "#EEF3F8"], seed: 9 },
};
export function create(o) {
  const C = fit(o.palette, 8), R = new Rng(o.seed), S = new Smoke(R), D = meta.duration;
  // o corpo: coluna de volumes da bota ao capuz, puxada para a frente
  for (let i = 0; i < 26; i++) {
    const h = R.range(0, 38);
    S.add({ x: R.range(-7, 6), y: -h, vx: R.range(60, 230) * (0.6 + h / 60), vy: R.range(-14, 10), r0: R.range(4, 7), r1: R.range(9, 15), life: R.range(0.4, 0.85), a: 0.85, b: R.range(0.35, 0.95), drag: 4.2, rise: 22, grow: 5 });
  }
  // rente ao chão, o que sobra rola para trás
  for (let i = 0; i < 14; i++) S.add({ x: R.range(-6, 6), y: -R.range(0, 5), vx: R.range(-120, 40), vy: R.range(-6, 0), r0: 3, r1: R.range(7, 11), life: R.range(0.5, 0.95), a: 0.7, b: R.range(0.3, 0.7), drag: 4, rise: 10, grow: 4 });
  const wisps = Array.from({ length: 9 }, () => ({ y: -R.range(4, 36), v: R.range(170, 330), n: R.range(16, 34), t0: R.range(0, 0.08), life: R.range(0.18, 0.32) }));
  let t = 0;
  return {
    update(dt) { t += dt; S.update(dt); },
    draw(p) {
      if (t >= D) return;
      // penumbra que acompanha a massa: é ela que dá o degradê suave entre a fumaça e o piso
      p.glow(18 + 40 * t, -20, 40, C[4], 0.34 * Math.max(0, 1 - t / 0.55));
      p.glow(46 + 30 * t, -14, 30, C[3], 0.30 * Math.max(0, 1 - t / 0.8));
      cloud(p, S.puffs(), C.slice(0, 6), C.slice(0, 6), { dens: 1.7, max: 0.92, clip: (x, y) => y < 6 });
      for (const w of wisps) {
        const k = (t - w.t0) / w.life;
        if (k <= 0 || k >= 1) continue;
        const x = w.v * (t - w.t0);
        p.line(x, w.y, x - w.n * (1 - k * 0.4), w.y, C[4], (u) => (1 - k) * (1 - u) * 0.6);
      }
    },
  };
}
