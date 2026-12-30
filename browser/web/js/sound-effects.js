const VOLUME_KEY = "mooncraft.soundEffectsVolume";
const MAX_VOICES = 5;

function loadVolume() {
  try {
    const stored = localStorage.getItem(VOLUME_KEY);
    if (/^(?:100|[1-9]?\d)$/.test(stored)) return Number(stored);
  } catch {
    // Storage may be disabled even when the game itself can run.
  }
  return 30;
}

// The preference belongs to the browser, not to any one world.
let volume = loadVolume();

export function createSoundEffects(canvas, canControl) {
  const buffers = new Map();
  const voices = new Map();
  let context;
  let output;

  const audible = () => volume > 0 && !document.hidden && document.hasFocus() && canControl();

  const unlock = (event) => {
    if (!event.isTrusted || !audible() || !window.AudioContext) return;
    try {
      context ??= new AudioContext();
      if (!output) {
        const gain = context.createGain();
        gain.gain.value = volume / 100;
        gain.connect(context.destination);
        output = gain;
      }
      if (context.state === "suspended") context.resume().catch(() => {});
    } catch {
      // Audio is optional. Only another user gesture can retry setup.
    }
  };
  const onKeyDown = (event) => {
    if (!event.repeat && document.pointerLockElement === canvas) unlock(event);
  };

  const release = (voice) => {
    voice.onended = null;
    voice.disconnect();
    voices.get(voice)?.disconnect();
    voices.delete(voice);
  };
  const stop = () => {
    for (const voice of voices.keys()) {
      voice.stop();
      release(voice);
    }
  };
  const onVisibilityChange = () => {
    if (document.hidden) stop();
  };
  canvas.addEventListener("mousedown", unlock);
  window.addEventListener("keydown", onKeyDown);
  window.addEventListener("blur", stop);
  document.addEventListener("visibilitychange", onVisibilityChange);

  return {
    get volume() { return volume; },
    setVolume(percent) {
      volume = percent;
      if (output) output.gain.value = volume / 100;
      if (!volume) stop();
      try {
        localStorage.setItem(VOLUME_KEY, String(volume));
      } catch {
        // Keep the requested volume for this page session.
      }
    },
    play({ synthesize, stereo }) {
      // Drop events while unlocking rather than replaying them out of time.
      if (!output || context.state !== "running" || voices.size >= MAX_VOICES || !audible()) return;
      try {
        let buffer = buffers.get(synthesize);
        if (!buffer) {
          const samples = synthesize(context.sampleRate);
          buffer = context.createBuffer(1, samples.length, context.sampleRate);
          buffer.copyToChannel(samples, 0);
          buffers.set(synthesize, buffer);
        }
        const voice = context.createBufferSource();
        voice.buffer = buffer;
        voice.playbackRate.value = 0.96 + Math.random() * 0.08;
        // A centered warning still needs the same equal-power mix as a side warning.
        const panner = stereo ? context.createStereoPanner() : null;
        if (panner) {
          panner.pan.value = stereo.pan;
          panner.connect(output);
        }
        voice.connect(panner ?? output);
        voice.onended = () => release(voice);
        voice.start();
        voices.set(voice, panner);
      } catch {
        // An unavailable audio device must not interrupt a MoonBit tick.
      }
    },
    stop,
    dispose() {
      canvas.removeEventListener("mousedown", unlock);
      window.removeEventListener("keydown", onKeyDown);
      window.removeEventListener("blur", stop);
      document.removeEventListener("visibilitychange", onVisibilityChange);
      stop();
      buffers.clear();
      output?.disconnect();
      output = undefined;
      context?.close().catch(() => {});
    },
  };
}
