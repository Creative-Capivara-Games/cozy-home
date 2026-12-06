export const databaseName = 'cozy-home-saves';
export const storeName = 'slots';
export const starterItems = ['sofa', 'fixed_shelf', 'plant', 'floor_lamp'];

export function readCurrentSave(page) {
  return page.evaluate(({ databaseName, storeName }) => new Promise((resolve, reject) => {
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
      const request = read.objectStore(storeName).get('current');
      read.oncomplete = () => {
        db.close();
        resolve(request.result);
      };
      read.onabort = () => {
        db.close();
        reject(read.error);
      };
    };
  }), { databaseName, storeName });
}

export async function seedCorruptPrimary(page) {
  const route = '**/__cozy_home_test_storage__';
  await page.route(route, request => request.fulfill({ contentType: 'text/html', body: '<!doctype html>' }));
  await page.goto('/__cozy_home_test_storage__');
  await page.evaluate(({ databaseName, storeName, starterItems }) => new Promise((resolve, reject) => {
    const open = indexedDB.open(databaseName, 1);
    open.onupgradeneeded = () => open.result.createObjectStore(storeName);
    open.onerror = () => reject(open.error);
    open.onsuccess = () => {
      const db = open.result;
      const write = db.transaction(storeName, 'readwrite');
      const store = write.objectStore(storeName);
      store.put('{', 'current');
      store.put(JSON.stringify({
        schema_version: 1, revision: 1, owned_item_ids: starterItems, completed_activity_ids: [], placements: [],
      }), 'backup');
      write.oncomplete = () => {
        db.close();
        resolve();
      };
      write.onabort = () => {
        db.close();
        reject(write.error);
      };
    };
  }), { databaseName, storeName, starterItems });
  await page.unroute(route);
}
