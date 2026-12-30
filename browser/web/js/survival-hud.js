// Original Mooncraft pixel art. The same silhouette marks spent and remaining units.
const HEART = [
  "...##..##...",
  "..#rr##rr#..",
  ".#rwwrrrrr#.",
  ".#rwrrrrrr#.",
  ".#rrrrrrrd#.",
  "..#rrrrrd#..",
  "...#rrrd#...",
  "....#rd#....",
  ".....##.....",
  "............",
];
const BREAD = [
  "............",
  "......###...",
  "....##ywy#..",
  "...#wyoyyy#.",
  "..#yoyyyyo#.",
  ".#wyyyyoo#..",
  ".#yyooo##...",
  "..#oo##.....",
  "...##.......",
  "............",
];
const BUBBLE = [
  "....####....",
  "...#wccc#...",
  "..#wwcbbb#..",
  "..#wcbbbb#..",
  "..#cbbbbb#..",
  "..#bbbbbc#..",
  "...#bbcc#...",
  "....####....",
  "............",
  "............",
];
const COLORS = {
  "#": "#171321", w: "#fffcea", r: "#ff4356", d: "#b62049",
  y: "#ffc453", o: "#bd6225", c: "#a4faff", b: "#27a9ef",
};
const ICONS = 10;
const HALF_UNITS = ICONS * 2;

function createMeter(parent, label, sprite, maximum, fromRight) {
  const canvas = document.createElement("canvas");
  const pitch = sprite[0].length;
  canvas.width = pitch * ICONS;
  canvas.height = sprite.length;
  canvas.setAttribute("role", "meter");
  canvas.setAttribute("aria-label", label);
  canvas.setAttribute("aria-valuemax", maximum);
  parent.appendChild(canvas);
  const ctx = canvas.getContext("2d");
  let displayed;
  const show = (value) => {
    // Regeneration starts on the very next tick: don't show full before it finishes.
    const halves = value > 0 ? Math.max(1, Math.floor(value * HALF_UNITS / maximum)) : 0;
    if (halves === displayed) return;
    displayed = halves;
    canvas.setAttribute("aria-valuenow", halves * maximum / HALF_UNITS);
    const filled = halves * pitch / 2;
    for (let x = 0; x < canvas.width; x++) {
      const remaining = (fromRight ? canvas.width - 1 - x : x) < filled;
      for (let y = 0; y < sprite.length; y++) {
        const pixel = sprite[y][x % pitch];
        if (pixel === ".") continue;
        ctx.fillStyle = remaining || pixel === "#" ? COLORS[pixel] : "#4e4753";
        ctx.fillRect(x, y, 1, 1);
      }
    }
  };
  return { canvas, show };
}

export function createSurvivalHud(root, syncDamageHint) {
  const maxAir = window.mcPlayerMaxAir;
  const air = createMeter(root, "Air (seconds)", BUBBLE, maxAir, true);
  const health = createMeter(root, "Health", HEART, window.mcPlayerMaxHealth, false);
  const food = createMeter(root, "Food", BREAD, window.mcPlayerMaxHunger, true);
  let previousHint;
  return (player) => {
    const hidden = player.game_mode !== "survival";
    if (root.hidden !== hidden) root.hidden = hidden;
    const alive = !hidden && !player.dead;
    const hint = alive ? player.damage_hint : undefined;
    if (hint && hint !== previousHint) {
      health.canvas.animate(
        [{ filter: "brightness(1.7)" }, { filter: "brightness(1)" }],
        { duration: 220, easing: "ease-out" },
      );
    }
    previousHint = hint;
    syncDamageHint(hint, alive);
    if (hidden) return;
    health.show(player.health);
    food.show(player.hunger);
    const full = player.air >= maxAir;
    if (air.canvas.hidden !== full) air.canvas.hidden = full;
    if (!full) air.show(player.air);
  };
}
