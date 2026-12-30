import { decodeSaveSummary } from "../mooncraft-browser/mooncraft-browser.js";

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

function normalizeSlot(record) {
  if (!record || typeof record !== "object") return null;
  if (typeof record.id !== "string" || record.id.length === 0) return null;
  // Only an explicit null denotes an unplayed slot. Undefined is unreadable.
  const payload = Object.hasOwn(record, "payload") ? record.payload : undefined;
  return {
    id: record.id,
    name: typeof record.name === "string" && record.name.length > 0
      ? record.name
      : "Untitled World",
    createdAt: Number.isFinite(Number(record.createdAt))
      ? Number(record.createdAt)
      : 0,
    newWorldType: typeof record.newWorldType === "string" && record.newWorldType.length > 0
      ? record.newWorldType
      : null,
    newWorldHeight: Number.isSafeInteger(Number(record.newWorldHeight))
      ? Number(record.newWorldHeight)
      : null,
    ...(payload === null && Object.hasOwn(record, "newGameMode")
      ? { newGameMode: record.newGameMode }
      : {}),
    payload: payload === null || typeof payload === "string" ? payload : undefined,
  };
}

function makeSaveId() {
  if (typeof globalThis.crypto?.randomUUID === "function") {
    return globalThis.crypto.randomUUID();
  }
  return `${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 10)}`;
}

function slotActivityTime(slot) {
  const payload = parseSavePayload(slot.payload);
  return payload?.savedAt ?? slot.createdAt;
}

function parseSavePayload(text) {
  if (typeof text !== "string" || text.length === 0) return null;
  // Schema validation is owned by MoonBit (`level/save`); this only adapts the
  // decoded summary to the save-menu shape.
  const summary = decodeSaveSummary(text);
  if (!summary) return null;
  return {
    seed: Number(summary.seed),
    worldType: summary.world_type,
    height: Number(summary.height),
    savedAt: Number(summary.saved_at),
    blockDeltaCount: Number(summary.block_delta_count),
  };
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
    .map(normalizeSlot)
    .filter((slot) => slot !== null)
    .sort((left, right) => slotActivityTime(right) - slotActivityTime(left));
}

async function createSaveSlot(name, worldType, worldHeight, gameMode) {
  const slot = {
    id: makeSaveId(),
    name: typeof name === "string" && name.trim().length > 0 ? name.trim() : "New World",
    createdAt: Date.now(),
    newWorldType: typeof worldType === "string" && worldType.length > 0 ? worldType : null,
    newWorldHeight: Number.isSafeInteger(worldHeight) ? worldHeight : null,
    ...(gameMode === undefined ? {} : { newGameMode: gameMode }),
    payload: null,
  };
  await runStoreRequest("readwrite", (store) => store.add(slot));
  return slot;
}

async function deleteSaveSlot(slotId) {
  await runStoreRequest("readwrite", (store) => store.delete(slotId));
}

async function writeSavePayload(slotId, payload) {
  if (!parseSavePayload(payload)) {
    throw new Error("Refusing to persist an invalid Mooncraft save payload");
  }
  const database = await openDatabase();
  const transaction = database.transaction(SAVE_STORE_NAME, "readwrite");
  const store = transaction.objectStore(SAVE_STORE_NAME);
  let updatedSlot = null;
  const completed = transactionResult(transaction);
  const readRequest = store.get(slotId);
  readRequest.onerror = () => transaction.abort();
  readRequest.onsuccess = () => {
    const slot = normalizeSlot(readRequest.result);
    // The stored record may have changed since the menu opened.
    if (!slot || (slot.payload !== null && !parseSavePayload(slot.payload))) return;
    updatedSlot = {
      id: slot.id,
      name: slot.name,
      createdAt: slot.createdAt,
      newWorldType: null,
      newWorldHeight: null,
      payload,
    };
    store.put(updatedSlot);
  };
  await completed;
  if (!updatedSlot) {
    throw new Error(`Save slot ${slotId} is missing or unreadable`);
  }
  return updatedSlot;
}

function createSaveWriter(slotId) {
  let pending = Promise.resolve();
  return {
    enqueue(payload) {
      const write = pending.then(() => writeSavePayload(slotId, payload));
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
  parseSavePayload,
};
