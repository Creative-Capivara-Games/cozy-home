export const databaseName = 'cozy-home-saves';
export const storeName = 'slots';
export const starterItems = ['sofa', 'fixed_shelf', 'plant', 'floor_lamp'];

export function readSaveSlot(page, slot = 'current') {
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
  }), { databaseName, storeName, slot });
}

export async function seedSaveSlots(page, { current, backup }) {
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
  }), { databaseName, storeName, current, backup });
  await page.unroute(route);
}
