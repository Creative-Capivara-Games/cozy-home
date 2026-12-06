(() => {
  const database = 'cozy-home-saves';
  const storeName = 'slots';

  function openDatabase() {
    return new Promise((resolve, reject) => {
      const request = indexedDB.open(database, 1);
      let blocked = false;
      request.onblocked = () => {
        blocked = true;
        reject();
      };
      request.onupgradeneeded = () => request.result.createObjectStore(storeName);
      request.onerror = () => reject();
      request.onsuccess = () => {
        const db = request.result;
        db.onversionchange = () => db.close();
        if (blocked) db.close();
        else resolve(db);
      };
    });
  }

  async function access(expected, next) {
    const db = await openDatabase();
    try {
      return await new Promise((resolve, reject) => {
        const transaction = next
          ? db.transaction(storeName, 'readwrite', { durability: 'strict' })
          : db.transaction(storeName, 'readonly');
        let result;
        transaction.oncomplete = () => resolve(result);
        transaction.onabort = () => reject();
        const slots = transaction.objectStore(storeName);
        const current = slots.get('current');
        const backup = slots.get('backup');

        current.onsuccess = backup.onsuccess = () => {
          if (current.readyState !== 'done' || backup.readyState !== 'done') return;
          const snapshot = { current: current.result ?? null, backup: backup.result ?? null };
          if ([snapshot.current, snapshot.backup].some(value => value !== null && typeof value !== 'string')) {
            transaction.abort();
            return;
          }
          if (!next) {
            result = { code: 'ok', slots: snapshot };
            return;
          }
          // IndexedDB serializes readwrite transactions across tabs on this store.
          if (expected.current !== snapshot.current || expected.backup !== snapshot.backup) {
            result = { code: 'conflict' };
            return;
          }
          slots.put(next.current, 'current');
          if (next.backup !== snapshot.backup) slots.put(next.backup, 'backup');
          result = { code: 'ok' };
        };
      });
    } finally {
      db.close();
    }
  }

  function reply(operation, callback) {
    operation.then(
      result => callback(JSON.stringify(result)),
      () => callback('{"code":"unavailable"}'),
    );
  }

  return {
    read(callback) {
      reply(access(null, null), callback);
    },
    commit(expected, next, callback) {
      reply(access(JSON.parse(expected), JSON.parse(next)), callback);
    },
  };
})()
