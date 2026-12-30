// @id          speed-keys
// @name        倍速快捷键
// @version     1.0.0
// @description Shift+↑ 加快，Shift+↓ 放慢，每次 0.25
const step = by => () => { const now = api.player.state(); if (now) api.player.rate(Math.min(4, Math.max(0.25, now.rate + by))); };
api.hotkey('Shift+Up', step(0.25));
api.hotkey('Shift+Down', step(-0.25));
