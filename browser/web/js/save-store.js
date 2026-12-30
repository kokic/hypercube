import { decodeSave, getStartingGameModes } from "../mooncraft-browser/mooncraft-browser.js";
import { isWorldTypeName, normalizeInfiniteWorldHeight } from "../mooncraft/level/level.js";

const DATABASE_NAME = "mooncraft";
const SAVE_STORE_NAME = "saves";

let databasePromise = null;

function requestResult(request) {
  return new Promise((resolve, reject) => {
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error ?? new Error("IndexedDB request failed"));
  });
}

function transactionResult(transaction) {
  return new Promise((resolve, reject) => {
    transaction.oncomplete = () => resolve();
    transaction.onerror = () => reject(transaction.error ?? new Error("IndexedDB transaction failed"));
    transaction.onabort = () => reject(transaction.error ?? new Error("IndexedDB transaction aborted"));
  });
}

function openDatabase() {
  if (databasePromise) return databasePromise;
  if (typeof globalThis.indexedDB === "undefined") {
    return Promise.reject(new Error("IndexedDB is unavailable"));
  }
  databasePromise = new Promise((resolve, reject) => {
    const schemaVersion = globalThis.mcSaveSchemaVersion;
    if (typeof schemaVersion !== "number") {
      reject(new Error("publishMooncraftConfig must run before IndexedDB access"));
    }
    const request = globalThis.indexedDB.open(DATABASE_NAME, schemaVersion);
    request.onupgradeneeded = () => {
      const database = request.result;
      // A save payload upgrade must not erase the player's existing slots.
      if (!database.objectStoreNames.contains(SAVE_STORE_NAME)) {
        database.createObjectStore(SAVE_STORE_NAME, { keyPath: "id" });
      }
    };
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error ?? new Error("Failed to open IndexedDB"));
    request.onblocked = () => reject(new Error("IndexedDB upgrade is blocked by another tab"));
  }).catch((error) => {
    databasePromise = null;
    throw error;
  });
  return databasePromise;
}

function readSave(payload) {
  return typeof payload === "string" && payload.length > 0 ? decodeSave(payload) : null;
}

function parseNewWorld(record) {
  const worldType = record.newWorldType;
  if (typeof worldType !== "string" || worldType === "Design" || !isWorldTypeName(worldType)) return null;

  const height = worldType === "Infinite"
    ? record.newWorldHeight
    : globalThis.mcInfiniteWorldDefaultHeight;
  if (!Number.isSafeInteger(height)) return null;
  if (worldType === "Infinite" && normalizeInfiniteWorldHeight(height) !== height) return null;

  const modes = getStartingGameModes();
  const gameMode = Object.hasOwn(record, "newGameMode") ? record.newGameMode : modes[0];
  if (!modes.includes(gameMode)) return null;

  const hasSeed = Object.hasOwn(record, "newWorldSeed");
  const seed = hasSeed ? record.newWorldSeed : null;
  if (hasSeed && (!Number.isInteger(seed) || seed < 0 || seed > 0xffffffff)) return null;
  return { kind: "new", worldType, height, gameMode, seed };
}

function parseSlot(record) {
  if (typeof record?.id !== "string" || !record.id) return null;
  const slot = {
    record,
    name: typeof record.name === "string" && record.name ? record.name : "Untitled World",
    createdAt: Number.isFinite(record.createdAt) ? record.createdAt : 0,
  };
  // Only an explicit null denotes an unplayed slot. Missing data must not start a new world.
  const payload = Object.hasOwn(record, "payload") ? record.payload : undefined;
  if (payload === null) {
    const world = parseNewWorld(record);
    if (world) return { slot: { ...slot, ...world } };
  } else {
    const save = readSave(payload);
    if (save) {
      return {
        slot: { ...slot, kind: "saved", summary: save.summary },
        tryLaunch: save.try_launch,
      };
    }
  }
  return { slot: { ...slot, kind: "unreadable" } };
}

function makeSaveId() {
  if (typeof globalThis.crypto?.randomUUID === "function") {
    return globalThis.crypto.randomUUID();
  }
  return `${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 10)}`;
}

function slotActivityTime(slot) {
  return slot.kind === "saved" ? slot.summary.saved_at : slot.createdAt;
}

// Observe request and transaction failures together; resolve only after commit.
async function runStoreRequest(mode, request) {
  const database = await openDatabase();
  const transaction = database.transaction(SAVE_STORE_NAME, mode);
  const completed = transactionResult(transaction);
  const result = requestResult(request(transaction.objectStore(SAVE_STORE_NAME)));
  const [value] = await Promise.all([result, completed]);
  return value;
}

async function listSaveSlots() {
  const records = await runStoreRequest("readonly", (store) => store.getAll());
  return records
    // Do not retain decoded worlds through their launch callbacks in the menu.
    .map((record) => parseSlot(record)?.slot)
    .filter((slot) => slot !== undefined)
    .sort((left, right) => slotActivityTime(right) - slotActivityTime(left));
}

function resolveWorldSeed(seed) {
  if (seed !== null) return seed;
  if (typeof globalThis.crypto?.getRandomValues !== "function") {
    throw new Error("Cannot generate a world seed: crypto.getRandomValues is unavailable.");
  }
  const value = new Uint32Array(1);
  globalThis.crypto.getRandomValues(value);
  return value[0];
}

async function createSaveSlot(name, world) {
  const seed = resolveWorldSeed(world.seed);
  const record = {
    id: makeSaveId(),
    name,
    createdAt: Date.now(),
    newWorldType: world.worldType,
    newWorldHeight: world.worldType === "Infinite" ? world.height : null,
    ...(world.gameMode === getStartingGameModes()[0] ? {} : { newGameMode: world.gameMode }),
    newWorldSeed: seed,
    payload: null,
  };
  await runStoreRequest("readwrite", (store) => store.add(record));
  return { record, name, createdAt: record.createdAt, ...world, seed };
}

// Slot fields are primitives, including the exact serialized world. Neither
// menu defaults nor a timestamp alone identify the record we actually read.
function sameRecord(current, expected) {
  if (!current) return false;
  const keys = Object.keys(expected);
  return keys.length === Object.keys(current).length &&
    keys.every((key) => Object.hasOwn(current, key) && Object.is(current[key], expected[key]));
}

function deleteSaveSlot(expected) {
  return updateSaveSlot(expected.id, (store, current) => {
    if (!sameRecord(current, expected)) {
      throw new Error("This world changed or was deleted. Reload the save list before deleting.");
    }
    store.delete(expected.id);
  });
}

async function updateSaveSlot(slotId, update) {
  const database = await openDatabase();
  const transaction = database.transaction(SAVE_STORE_NAME, "readwrite");
  const store = transaction.objectStore(SAVE_STORE_NAME);
  const completed = transactionResult(transaction);
  const result = new Promise((resolve, reject) => {
    const read = store.get(slotId);
    read.onerror = () => reject(read.error);
    read.onsuccess = () => {
      try {
        // Queue any mutation synchronously while this readwrite transaction is active.
        resolve(update(store, read.result));
      } catch (error) {
        reject(error);
        transaction.abort();
      }
    };
  });
  const [value] = await Promise.all([result, completed]);
  return value;
}

function openSaveSlot(selected) {
  return updateSaveSlot(selected.id, (store, record) => {
    if (!record || !Object.is(record.createdAt, selected.createdAt)) {
      throw new Error("This world was deleted or replaced. Reload the save list.");
    }
    const opened = parseSlot(record);
    if (!opened || opened.slot.kind === "unreadable") {
      throw new Error("Cannot open this world: invalid or unsupported save data.");
    }
    const { slot } = opened;
    if (slot.kind !== "new" || slot.seed !== null) return opened;
    const seed = resolveWorldSeed(slot.seed);
    const seeded = { ...record, newWorldSeed: seed };
    store.put(seeded);
    return { slot: { ...slot, record: seeded, seed } };
  });
}

async function writeSavePayload(expected, payload) {
  if (!readSave(payload)) {
    throw new Error("Refusing to persist an invalid Mooncraft save payload");
  }
  return updateSaveSlot(expected.id, (store, current) => {
    if (!sameRecord(current, expected)) return null;
    const updatedSlot = {
      id: current.id,
      name: current.name,
      createdAt: current.createdAt,
      newWorldType: null,
      newWorldHeight: null,
      payload,
    };
    store.put(updatedSlot);
    return updatedSlot;
  });
}

function createSaveWriter(expected) {
  let pending = Promise.resolve();
  return {
    enqueue(payload) {
      const write = pending.then(async () => {
        const committed = await writeSavePayload(expected, payload);
        if (!committed) return false;
        expected = committed;
        return true;
      });
      pending = write.catch(() => undefined);
      return write;
    },
  };
}

export {
  createSaveSlot,
  createSaveWriter,
  deleteSaveSlot,
  listSaveSlots,
  openSaveSlot,
  slotActivityTime,
};
