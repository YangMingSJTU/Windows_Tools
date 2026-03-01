const state = {
  defaults: null,
  options: null,
  presets: {},
  activePresetId: null,
};

function byId(id) {
  return document.getElementById(id);
}

function setOutput(payload) {
  byId("output").textContent = typeof payload === "string" ? payload : JSON.stringify(payload, null, 2);
}

function toHexColor(value, fallback) {
  if (typeof value !== "string" || !/^#[0-9a-f]{6}$/i.test(value)) {
    return fallback;
  }
  return value.toLowerCase();
}

function buildThemeFromForm() {
  const shells = [];
  if (byId("shell-cmd").checked) shells.push("cmd");
  if (byId("shell-powershell").checked) shells.push("powershell");
  if (byId("shell-pwsh").checked) shells.push("pwsh");

  const preset = state.presets[state.activePresetId] || state.defaults;
  const ansi = [...preset.colors.ansi];
  ansi[0] = byId("color-background").value;
  ansi[7] = byId("color-foreground").value;
  ansi[15] = byId("color-foreground").value;

  return {
    font: {
      family: byId("font-family").value,
      size: Number(byId("font-size").value),
    },
    colors: {
      background: toHexColor(byId("color-background").value, state.defaults.colors.background),
      foreground: toHexColor(byId("color-foreground").value, state.defaults.colors.foreground),
      ansi,
    },
    cursor: {
      shape: byId("cursor-shape").value,
      color: toHexColor(byId("color-cursor").value, state.defaults.cursor.color),
    },
    window: {
      opacity: Number(byId("window-opacity").value),
      padding: state.defaults.window.padding,
    },
    target: {
      shells: shells.length > 0 ? shells : ["cmd", "powershell", "pwsh"],
    },
    compat: {
      applyLegacyConsole: true,
    },
  };
}

function paintPreview(terminalElement, previewItem, theme) {
  const body = terminalElement.querySelector(".terminal-body");
  const title = terminalElement.querySelector(".terminal-title");
  const opacity = Math.max(30, Math.min(100, theme.window.opacity)) / 100;

  title.textContent = previewItem.title;
  body.textContent = `${previewItem.prompt}\n${previewItem.lines.join("\n")}`;
  body.style.fontFamily = `"${theme.font.family}", Consolas, monospace`;
  body.style.fontSize = `${theme.font.size}px`;
  terminalElement.style.backgroundColor = theme.colors.background;
  terminalElement.style.color = theme.colors.foreground;
  terminalElement.style.opacity = `${opacity}`;
}

async function syncPreview() {
  const theme = buildThemeFromForm();
  byId("font-size-value").textContent = `${theme.font.size}px`;
  byId("window-opacity-value").textContent = `${theme.window.opacity}%`;

  const res = await fetch("/api/preview/render", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ theme }),
  });

  const payload = await res.json();
  if (!payload.success) {
    setOutput(payload);
    return;
  }

  const preview = payload.preview;
  paintPreview(byId("preview-cmd"), preview.previews[0], preview.appliedTheme);
  paintPreview(byId("preview-powershell"), preview.previews[1], preview.appliedTheme);
}

function applyPresetToForm(presetTheme) {
  const theme = {
    ...state.defaults,
    ...presetTheme,
    colors: { ...state.defaults.colors, ...presetTheme.colors },
    cursor: { ...state.defaults.cursor, ...presetTheme.cursor },
    font: { ...state.defaults.font, ...presetTheme.font },
    window: { ...state.defaults.window, ...presetTheme.window },
  };

  byId("color-background").value = toHexColor(theme.colors.background, "#000000");
  byId("color-foreground").value = toHexColor(theme.colors.foreground, "#ffffff");
  byId("color-cursor").value = toHexColor(theme.cursor.color, "#ffffff");
  byId("cursor-shape").value = theme.cursor.shape;
  byId("font-size").value = Number(theme.font.size);
  byId("window-opacity").value = Number(theme.window.opacity);
}

async function loadBackups() {
  const list = byId("backup-list");
  list.innerHTML = "";

  const res = await fetch("/api/theme/backups");
  const payload = await res.json();
  if (!payload.success) {
    setOutput(payload);
    return;
  }

  for (const item of payload.backups) {
    const li = document.createElement("li");
    li.textContent = `${item.backupId} | ${item.createdAt}`;
    li.addEventListener("click", () => {
      byId("backup-id").value = item.backupId;
    });
    list.appendChild(li);
  }
}

async function generateScript() {
  const theme = buildThemeFromForm();
  const res = await fetch("/api/script/generate", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ theme }),
  });
  const payload = await res.json();
  if (!payload.success) {
    setOutput(payload);
    return;
  }

  const blob = new Blob([payload.script], { type: "text/plain;charset=utf-8" });
  const link = document.createElement("a");
  link.href = URL.createObjectURL(blob);
  link.download = payload.fileName || "Apply-TerminalBeautify.ps1";
  document.body.appendChild(link);
  link.click();
  document.body.removeChild(link);
  URL.revokeObjectURL(link.href);

  setOutput({ message: "Script generated.", fileName: link.download });
}

async function applyTheme() {
  const theme = buildThemeFromForm();
  const dryRun = byId("dry-run").checked;
  const res = await fetch(`/api/theme/apply?dryRun=${dryRun ? "true" : "false"}`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ theme }),
  });
  const payload = await res.json();
  setOutput(payload);
  await loadBackups();
}

async function rollbackTheme() {
  const backupId = byId("backup-id").value.trim();
  const body = backupId ? { backupId } : {};
  const res = await fetch("/api/theme/rollback", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(body),
  });
  const payload = await res.json();
  setOutput(payload);
  await loadBackups();
}

async function bootstrap() {
  const res = await fetch("/api/config/defaults");
  const payload = await res.json();
  if (!payload.success) {
    setOutput(payload);
    return;
  }

  state.defaults = payload.theme;
  state.options = payload.options;

  for (const preset of payload.options.presets) {
    state.presets[preset.id] = preset.theme;
  }

  const presetSelect = byId("preset");
  payload.options.presets.forEach((preset) => {
    const option = document.createElement("option");
    option.value = preset.id;
    option.textContent = preset.name;
    presetSelect.appendChild(option);
  });
  state.activePresetId = payload.options.presets[0].id;
  presetSelect.value = state.activePresetId;

  const fontSelect = byId("font-family");
  payload.options.fonts.forEach((font) => {
    const option = document.createElement("option");
    option.value = font;
    option.textContent = font;
    fontSelect.appendChild(option);
  });
  fontSelect.value = state.defaults.font.family;

  const cursorShapeSelect = byId("cursor-shape");
  payload.options.cursorShapes.forEach((shape) => {
    const option = document.createElement("option");
    option.value = shape;
    option.textContent = shape;
    cursorShapeSelect.appendChild(option);
  });
  cursorShapeSelect.value = state.defaults.cursor.shape;

  byId("font-size").value = state.defaults.font.size;
  byId("window-opacity").value = state.defaults.window.opacity;
  byId("color-background").value = state.defaults.colors.background;
  byId("color-foreground").value = state.defaults.colors.foreground;
  byId("color-cursor").value = state.defaults.cursor.color;

  applyPresetToForm(state.presets[state.activePresetId]);
  await syncPreview();
  await loadBackups();
}

function bindEvents() {
  byId("preset").addEventListener("change", async (event) => {
    state.activePresetId = event.target.value;
    applyPresetToForm(state.presets[state.activePresetId]);
    await syncPreview();
  });

  [
    "font-family",
    "font-size",
    "cursor-shape",
    "color-background",
    "color-foreground",
    "color-cursor",
    "window-opacity",
    "shell-cmd",
    "shell-powershell",
    "shell-pwsh",
  ].forEach((id) => {
    byId(id).addEventListener("input", () => {
      syncPreview().catch((err) => setOutput(err.message));
    });
  });

  byId("btn-generate").addEventListener("click", () => {
    generateScript().catch((err) => setOutput(err.message));
  });
  byId("btn-apply").addEventListener("click", () => {
    applyTheme().catch((err) => setOutput(err.message));
  });
  byId("btn-rollback").addEventListener("click", () => {
    rollbackTheme().catch((err) => setOutput(err.message));
  });
  byId("btn-refresh-backups").addEventListener("click", () => {
    loadBackups().catch((err) => setOutput(err.message));
  });
}

bindEvents();
bootstrap().catch((err) => setOutput(err.message));
