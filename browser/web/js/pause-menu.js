function ensurePauseMenuStyles() {
  if (document.getElementById("mc-pause-menu-style")) return;
  const style = document.createElement("style");
  style.id = "mc-pause-menu-style";
  style.textContent = `
    .mc-pause-menu {
      position: fixed;
      inset: 0;
      z-index: 50;
      display: grid;
      place-items: center;
      overflow-y: auto;
      padding: 20px;
      background: rgba(8, 12, 16, 0.55);
      font-family: system-ui, sans-serif;
    }
    .mc-pause-menu[hidden] { display: none; }
    .mc-pause-menu[inert] { z-index: 9; }
    .mc-pause-panel {
      width: min(360px, 100%);
      box-sizing: border-box;
      padding: 24px;
      border: 1px solid rgba(213, 224, 231, 0.22);
      border-radius: 6px;
      background: #20262a;
      box-shadow: 0 18px 42px rgba(0, 0, 0, 0.42);
      color: #f4f7f8;
      text-align: center;
    }
    .mc-pause-title {
      margin: 0 0 20px;
      font-size: 24px;
      font-weight: 650;
      letter-spacing: 0;
    }
    .mc-pause-actions {
      display: grid;
      gap: 10px;
    }
    .mc-pause-action {
      min-height: 42px;
      border: 1px solid transparent;
      border-radius: 4px;
      color: #ffffff;
      font: inherit;
      font-weight: 650;
      cursor: pointer;
    }
    .mc-pause-sound {
      display: grid;
      grid-template-columns: auto minmax(0, 1fr) 4.5ch;
      align-items: center;
      gap: 10px;
      min-height: 42px;
      font-size: 15px;
      font-weight: 600;
      font-variant-numeric: tabular-nums;
      text-align: right;
    }
    .mc-pause-sound[hidden] { display: none; }
    .mc-pause-sound input {
      width: 100%;
      margin: 0;
      accent-color: #3d91c9;
      cursor: pointer;
    }
    .mc-pause-action:focus-visible,
    .mc-pause-sound input:focus-visible {
      outline: 2px solid #d7ecff;
      outline-offset: 2px;
    }
    .mc-pause-resume {
      border-color: #3d91c9;
      background: #1976a8;
    }
    .mc-pause-resume:hover { background: #2387bb; }
    .mc-pause-save-quit {
      border-color: #975f56;
      background: #7f3f37;
    }
    .mc-pause-save-quit:hover { background: #975047; }
    .mc-pause-copy {
      width: 100%;
      margin-top: 14px;
    }
    .mc-pause-action:disabled {
      cursor: wait;
      opacity: 0.65;
    }
    .mc-pause-status {
      min-height: 18px;
      margin: 14px 0 0;
      color: #ffc1b8;
      font-size: 13px;
      line-height: 18px;
    }
  `;
  document.head.appendChild(style);
}

function createPauseMenu({
  parent = document.body,
  getPlayer,
  isChatOpen,
  sound,
  onRespawn,
  onToggle,
  onSaveAndQuit,
  designer = false,
} = {}) {
  ensurePauseMenuStyles();

  const host = document.createElement("div");
  host.className = "mc-pause-menu";
  host.hidden = true;
  host.setAttribute("role", "dialog");
  host.setAttribute("aria-modal", "true");
  host.setAttribute("aria-labelledby", "mc-menu-title");

  const panel = document.createElement("section");
  panel.className = "mc-pause-panel";
  const title = document.createElement("h1");
  title.className = "mc-pause-title";
  title.id = "mc-menu-title";
  panel.appendChild(title);

  const actions = document.createElement("div");
  actions.className = "mc-pause-actions";
  const resumeButton = document.createElement("button");
  resumeButton.className = "mc-pause-action mc-pause-resume";
  resumeButton.type = "button";

  const soundRow = document.createElement("label");
  soundRow.className = "mc-pause-sound";
  const volume = document.createElement("input");
  volume.type = "range";
  volume.valueAsNumber = sound.volume;
  const percent = document.createElement("span");
  percent.setAttribute("aria-hidden", "true");
  const showVolume = () => {
    percent.textContent = `${sound.volume}%`;
    volume.setAttribute("aria-valuetext", percent.textContent);
  };
  showVolume();
  volume.addEventListener("input", () => {
    sound.setVolume(volume.valueAsNumber);
    showVolume();
  });
  soundRow.append("Sound Effects", volume, percent);

  const saveQuitButton = document.createElement("button");
  saveQuitButton.className = "mc-pause-action mc-pause-save-quit";
  saveQuitButton.type = "button";
  actions.append(resumeButton, soundRow, saveQuitButton);
  panel.appendChild(actions);

  const status = document.createElement("p");
  status.className = "mc-pause-status";
  status.setAttribute("aria-live", "polite");
  // Keep the new action below the warning, away from a second click on Save and Quit.
  const copyButton = document.createElement("button");
  copyButton.className = "mc-pause-action mc-pause-save-quit mc-pause-copy";
  copyButton.type = "button";
  panel.append(status, copyButton);
  host.appendChild(panel);
  parent.appendChild(host);

  let open = false;
  let saving = false;
  let conflict = null;
  let message = "";

  const render = () => {
    const player = getPlayer();
    host.hidden = !open && !player.dead;
    if (host.hidden) return;
    // Death can occur while typing. Leave chat in front and preserve the draft.
    host.inert = isChatOpen();
    title.textContent = open ? "Game Menu"
      : player.damage_hint ? `You Died: ${player.damage_hint}` : "You Died";
    resumeButton.textContent = open ? "Resume Game" : "Respawn";
    soundRow.hidden = !open;
    volume.disabled = saving;
    saveQuitButton.hidden = !open || conflict !== null;
    copyButton.hidden = !open || conflict === null;
    status.hidden = !open;
    resumeButton.disabled = saving;
    saveQuitButton.disabled = saving;
    copyButton.disabled = saving;
    copyButton.textContent = saving ? "Saving..." : "Save a Copy and Quit";
    saveQuitButton.textContent = saving
      ? "Saving..."
      : designer
        ? "Exit Designer"
        : "Save and Quit";
    const warning = conflict === null ? ""
      : conflict === "deleted" ? "This save was deleted in another tab."
      : "This save changed in another tab.";
    status.textContent = warning
      ? `${warning} Your changes are not saved. Closing this tab will lose them. ${message}`.trimEnd()
      : message;
    if (!saving && !host.inert && document.hasFocus()) resumeButton.focus();
  };

  const setOpen = (next) => {
    if (saving || open === next) return;
    open = next;
    if (!open) message = "";
    render();
    onToggle();
  };

  const saveAndQuit = async (action) => {
    if (!open || saving || typeof onSaveAndQuit !== "function") return;
    saving = true;
    message = "";
    render();
    try {
      const result = await onSaveAndQuit(action);
      switch (result.kind) {
        case "quit":
          return;
        case "conflict":
          conflict = result.reason;
          break;
        case "blocked":
          message = result.message;
          break;
        case "menu-error":
          conflict = null;
          message = result.message;
          break;
      }
    } catch (error) {
      console.error("[save] failed to save and quit", error);
      message = "Unable to save the world.";
    }
    saving = false;
    render();
  };

  const onKeyDown = (event) => {
    if (event.code !== "Escape") return;
    event.preventDefault();
    event.stopImmediatePropagation();
    if (!event.repeat) setOpen(!open);
  };

  panel.addEventListener("keydown", (event) => {
    if (event.repeat && (event.key === "Enter" || event.code === "Space")) event.preventDefault();
  });
  resumeButton.addEventListener("click", () => {
    if (open) setOpen(false);
    else if (getPlayer().dead) onRespawn();
  });
  saveQuitButton.addEventListener("click", (event) => {
    if (event.detail <= 1 && conflict === null) void saveAndQuit("save");
  });
  copyButton.addEventListener("click", (event) => {
    if (event.detail <= 1 && conflict !== null) void saveAndQuit("copy");
  });
  window.addEventListener("keydown", onKeyDown, { capture: true });

  return {
    isOpen: () => open,
    sync: render,
    dispose: () => {
      window.removeEventListener("keydown", onKeyDown, { capture: true });
      host.remove();
    },
  };
}

export {
  createPauseMenu,
};
