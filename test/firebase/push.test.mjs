import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { createRequire } from 'node:module';
import { test } from 'node:test';

const require = createRequire(new URL('../../functions/index.js', import.meta.url));
const { initializeApp, deleteApp } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');
const { newProductHandler } = require('./notify_store');

test('push targets the active destination store and claims a duplicate event once', async () => {
  process.env.FIRESTORE_EMULATOR_HOST = '127.0.0.1:8080';
  const config = { projectId: 'demo-expiryguard' };
  const app = initializeApp(config, 'push-test-' + randomUUID());
  try {
    const db = getFirestore(app);
    const prefix = randomUUID();
    const users = db.collection('users');
    const targetId = prefix + '-store';
    const target = users.doc(targetId);
    await Promise.all([
      target.set({ role: 'store', isActive: true, fcmTokens: ['target', 'target', 'invalid'] }),
      users.doc(prefix + '-other').set({ role: 'store', isActive: true, fcmTokens: ['other'] }),
      users.doc(prefix + '-inactive').set({ role: 'store', isActive: false, fcmTokens: ['inactive'] }),
      users.doc(prefix + '-supplier').set({ role: 'supplier', isActive: true, fcmTokens: ['supplier'] }),
    ]);
    const sent = [];
    const handler = newProductHandler(db, {
      async sendEachForMulticast(message) {
        sent.push(message);
        return { responses: [{ success: true }, {
          success: false, error: { code: 'messaging/registration-token-not-registered' },
        }] };
      },
    });

    const event = {
      id: prefix + '-created',
      params: { batchId: prefix + '-batch' },
      data: { data: () => ({ storeId: targetId, productName: 'حليب', supplierId: prefix + '-supplier' }) },
    };
    await Promise.all([handler(event), handler(event), handler(event)]);
    await handler(event);
    for (const invalidRecipient of ['inactive', 'supplier', 'missing']) {
      await handler({
        ...event,
        id: prefix + '-' + invalidRecipient,
        data: { data: () => ({ storeId: prefix + '-' + invalidRecipient, productName: 'حليب' }) },
      });
    }

    assert.equal(sent.length, 1);
    assert.deepEqual(sent[0].tokens, ['target', 'invalid']);
    assert.equal(sent[0].notification.body, 'حليب');
    assert.equal(sent[0].data.batchId, event.params.batchId);
    assert.deepEqual((await target.get()).data().fcmTokens, ['target', 'target']);
    assert.deepEqual((await users.doc(prefix + '-other').get()).data().fcmTokens, ['other']);
  } finally {
    await deleteApp(app);
  }
});
