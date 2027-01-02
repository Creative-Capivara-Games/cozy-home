import { melHome } from './portrait-fixture.mjs';

export const databaseName = melHome ? 'cozy-home-mel' : 'cozy-home-saves';
export const storeName = 'slots';
export const starterItems = melHome
  ? ['cabinet', 'plant', 'radio', 'sofa', 'floor_lamp', 'rug', 'fixed_shelf', 'books', 'clock']
  : ['sofa', 'fixed_shelf', 'plant', 'floor_lamp'];

export const starterSave = melHome ? {
  schema_version: 6, revision: 1, owned_item_ids: starterItems, completed_activity_ids: [],
  completed_dialogue_episode_ids: [], mel: {
    finishes: {}, turns: {}, positions: {
      books: { mm: [1020, 3200, 1710], on: 'fixed_shelf' },
      clock: { mm: [21, 390, 1890], on: 'left' },
      fixed_shelf: { mm: [1020, 3200, 1710], on: 'back' },
      floor_lamp: { mm: [480, 340, 0], on: 'floor' },
      rug: { mm: [1950, 1432, 0], on: 'floor' },
      sofa: { mm: [524, 1632, 0], on: 'floor' },
    },
  },
} : {
  schema_version: 1, revision: 1, owned_item_ids: starterItems, completed_activity_ids: [], placements: [],
};
export function readSaveSlot(page, slot = 'current', name = databaseName) {
  return page.evaluate(({ databaseName, storeName, slot }) => new Promise((resolve, reject) => {
    const open = indexedDB.open(databaseName);
    open.onupgradeneeded = () => open.transaction.abort();
    open.onerror = () => reject(open.error);
    open.onsuccess = () => {
      const db = open.result;
      if (!db.objectStoreNames.contains(storeName)) {
        db.close();
        reject(new Error(`Missing save object store: ${storeName}`));
        return;
      }
      const read = db.transaction(storeName, 'readonly');
      const request = read.objectStore(storeName).get(slot);
      read.oncomplete = () => {
        db.close();
        resolve(request.result);
      };
      read.onabort = () => {
        db.close();
        reject(read.error);
      };
    };
  }), { databaseName: name, storeName, slot });
}

export async function seedSaveSlots(page, { current, backup }, name = databaseName) {
  const route = '**/__cozy_home_test_storage__';
  await page.route(route, request => request.fulfill({ contentType: 'text/html', body: '<!doctype html>' }));
  await page.goto('/__cozy_home_test_storage__');
  await page.evaluate(({ databaseName, storeName, current, backup }) => new Promise((resolve, reject) => {
    const open = indexedDB.open(databaseName, 1);
    open.onupgradeneeded = () => open.result.createObjectStore(storeName);
    open.onerror = () => reject(open.error);
    open.onsuccess = () => {
      const db = open.result;
      const write = db.transaction(storeName, 'readwrite');
      const store = write.objectStore(storeName);
      store.put(current, 'current');
      store.put(backup, 'backup');
      write.oncomplete = () => {
        db.close();
        resolve();
      };
      write.onabort = () => {
        db.close();
        reject(write.error);
      };
    };
  }), { databaseName: name, storeName, current, backup });
  await page.unroute(route);
}
