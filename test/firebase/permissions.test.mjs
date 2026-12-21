import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { after, before, test } from 'node:test';
import { deleteApp, initializeApp } from 'firebase/app';
import { getAuth, connectAuthEmulator, createUserWithEmailAndPassword } from 'firebase/auth';
import {
  collection, connectFirestoreEmulator, deleteDoc, doc, getDoc, getDocs,
  getFirestore, query, serverTimestamp, setDoc, setLogLevel, terminate, updateDoc,
  where, writeBatch,
} from 'firebase/firestore';
import {
  connectStorageEmulator, deleteObject, getStorage, listAll, ref, uploadBytes,
} from 'firebase/storage';

const projectId = 'demo-expiryguard';
setLogLevel('silent');
const bucket = 'demo-expiryguard.appspot.com';
const apps = [];
const run = randomUUID().slice(0, 8);
let supplierA, supplierB, storeA, storeB, guest;

before(async () => {
  const response = await fetch('http://127.0.0.1:8080/', { signal: AbortSignal.timeout(5000) });
  assert.ok(response.ok, 'Start the local Firestore emulator before running this suite');
});

function client(name) {
  const app = initializeApp({ projectId, apiKey: 'demo-key', storageBucket: bucket }, name);
  const auth = getAuth(app);
  const db = getFirestore(app);
  const storage = getStorage(app);
  connectAuthEmulator(auth, 'http://127.0.0.1:9099', { disableWarnings: true });
  connectFirestoreEmulator(db, '127.0.0.1', 8080);
  connectStorageEmulator(storage, '127.0.0.1', 9199);
  apps.push({ app, db });
  return { auth, db, storage };
}

async function account(name, role, code) {
  const c = client(name);
  const email = name + '-' + run + '@example.com';
  const { user } = await createUserWithEmailAndPassword(c.auth, email, 'test-password');
  const uid = user.uid;
  const write = writeBatch(c.db);
  write.set(doc(c.db, 'users', uid), {
    uid, email, fullName: name, role, isActive: true, createdAt: serverTimestamp(),
  });
  if (code) {
    write.set(doc(c.db, 'stores', uid), {
      storeId: uid, ownerId: uid, storeName: name, invitationCode: code,
      isActive: true, createdAt: serverTimestamp(),
    });
    write.set(doc(c.db, 'storeInvites', code), {
      storeId: uid, storeName: name, active: true, createdAt: serverTimestamp(),
    });
  }
  await write.commit();
  return { ...c, name, uid, email, code, user };
}

const denied = (request) => assert.rejects(request, { code: /^(permission-denied|storage\/unauthorized|storage\/unauthenticated)$/ });
const batchRef = (c, id) => doc(c.db, 'productBatches', id);
const linkRef = (actor, supplier, store) =>
  doc(actor.db, 'supplierStores', supplier.uid + '_' + store.uid);
const inviteRef = (c, code) => doc(c.db, 'storeInvites', code);
const linkData = (supplier, store, code = store.code) => ({
  supplierId: supplier.uid, supplierName: supplier.name, supplierEmail: supplier.email,
  storeId: store.uid, storeName: store.name, inviteCode: code, status: 'active',
  linkedAt: serverTimestamp(),
});
const batchData = (id, supplier, store, fields = {}) => ({
  batchId: id, supplierId: supplier.uid, supplierName: supplier.name,
  storeId: store.uid, storeName: store.name, productName: 'حليب', quantity: 2,
  productionDate: '2028-02-29', expiryDate: '2028-03-31',
  createdAt: serverTimestamp(), updatedAt: serverTimestamp(), ...fields,
});

async function media(path, actor) {
  const token = await actor?.user.getIdToken();
  return fetch('http://127.0.0.1:9199/v0/b/' + bucket + '/o/' +
    encodeURIComponent(path) + '?alt=media', {
    headers: token ? { Authorization: 'Firebase ' + token } : {},
  });
}

before(async () => {
  guest = client('guest');
  supplierA = await account('supplier-a', 'supplier');
  supplierB = await account('supplier-b', 'supplier');
  storeA = await account('store-a', 'store', 'A' + run.slice(0, 7).toUpperCase());
  storeB = await account('store-b', 'store', 'B' + run.slice(0, 7).toUpperCase());
});

after(async () => {
  await Promise.all(apps.map(async ({ app, db }) => {
    await terminate(db);
    await deleteApp(app);
  }));
});

test('invite lookups and links are scoped to their participants', async () => {
  const invite = await getDoc(inviteRef(supplierA, storeA.code));
  assert.equal(invite.data().storeId, storeA.uid);
  await denied(getDocs(collection(supplierA.db, 'storeInvites')));
  await denied(getDoc(inviteRef(guest, storeA.code)));
  await denied(deleteDoc(inviteRef(storeB, storeA.code)));
  await denied(updateDoc(inviteRef(storeA, storeA.code), { active: false }));
  await denied(setDoc(linkRef(supplierB, supplierA, storeA), linkData(supplierA, storeA)));
  await denied(setDoc(linkRef(supplierA, supplierA, storeB), linkData(supplierA, storeB, storeA.code)));
  await setDoc(linkRef(supplierA, supplierA, storeA), linkData(supplierA, storeA));
  await setDoc(linkRef(supplierB, supplierB, storeB), linkData(supplierB, storeB));
  assert.equal((await getDoc(linkRef(storeA, supplierA, storeA))).data().status, 'active');
  await denied(getDoc(linkRef(storeB, supplierA, storeA)));
  await denied(getDoc(linkRef(supplierB, supplierA, storeA)));
  await denied(getDoc(doc(storeA.db, 'stores', storeB.uid)));

  const newCode = 'C' + run.slice(0, 7).toUpperCase();
  const rotate = writeBatch(storeA.db);
  rotate.delete(inviteRef(storeA, storeA.code));
  rotate.set(inviteRef(storeA, newCode), {
    storeId: storeA.uid, storeName: storeA.name, active: true, createdAt: serverTimestamp(),
  });
  rotate.update(doc(storeA.db, 'stores', storeA.uid), { invitationCode: newCode });
  await rotate.commit();
  assert.equal((await getDoc(inviteRef(supplierB, storeA.code))).exists(), false);
  await denied(setDoc(linkRef(supplierB, supplierB, storeA), linkData(supplierB, storeA)));
  assert.equal((await getDoc(inviteRef(supplierB, newCode))).exists(), true);
});

test('batch operations are scoped and share input validation', async () => {
  const id = 'validation-' + run;
  const own = batchRef(supplierA, id);
  await denied(setDoc(own, batchData(id, supplierA, storeB)));
  await denied(setDoc(batchRef(storeA, id), batchData(id, storeA, storeA)));
  const invalid = [
    { productionDate: 20280229 }, { expiryDate: 20280331 },
    { productionDate: '2028-2-29' }, { expiryDate: '2028-03-31T00:00:00Z' },
    { productionDate: '2027-02-29' }, { expiryDate: '2028-04-31' },
    { productionDate: '2028-04-01' }, { quantity: 0 }, { quantity: 1.5 },
    { productName: '   ' }, { productName: 123 },
    { imagePath: 'product_images/another-batch/' + 'a'.repeat(32) },
    { imageUrl: 'https://example.com/picture.png' },
  ];
  for (const fields of invalid) {
    await denied(setDoc(own, batchData(id, supplierA, storeA, fields)));
  }
  await setDoc(own, batchData(id, supplierA, storeA));
  const second = 'other-' + run;
  await setDoc(batchRef(supplierB, second), batchData(second, supplierB, storeB));
  assert.equal((await getDoc(batchRef(storeA, id))).data().productName, 'حليب');
  await denied(getDoc(batchRef(storeB, id)));
  await denied(getDoc(batchRef(supplierB, id)));
  await denied(getDoc(batchRef(storeA, second)));
  await denied(getDocs(collection(storeA.db, 'productBatches')));
  const assigned = query(collection(storeA.db, 'productBatches'), where('storeId', '==', storeA.uid));
  assert.deepEqual((await getDocs(assigned)).docs.map((item) => item.id), [id]);
  for (const fields of invalid) await denied(updateDoc(own, fields));
  await denied(updateDoc(batchRef(storeA, id), { quantity: 8 }));
  await denied(updateDoc(batchRef(supplierB, id), { quantity: 8 }));
  await denied(deleteDoc(batchRef(storeA, id)));
  await denied(deleteDoc(batchRef(supplierB, id)));
  await updateDoc(own, { quantity: 8 });
  assert.equal((await getDoc(batchRef(storeA, id))).data().quantity, 8);
});

test('image create, authenticated read, replacement and deletion use the existing batch', async () => {
  const id = 'images-' + run;
  const own = batchRef(supplierA, id);
  const old = 'product_images/' + id + '/' + 'a'.repeat(32);
  const newer = 'product_images/' + id + '/' + 'b'.repeat(32);
  const metadata = { contentType: 'image/png' };
  const bytes = Uint8Array.of(10, 20, 30);
  const image = (actor, path = old) => ref(actor.storage, path);

  await denied(uploadBytes(image(supplierA), bytes, metadata));
  await setDoc(own, batchData(id, supplierA, storeA));
  await denied(uploadBytes(image(storeA), bytes, metadata));
  await denied(uploadBytes(image(supplierB), bytes, metadata));
  await denied(uploadBytes(image(supplierA), bytes, { contentType: 'text/plain' }));
  await uploadBytes(image(supplierA), bytes, metadata);
  await updateDoc(own, { imagePath: old });
  for (const actor of [supplierA, storeA]) {
    const response = await media(old, actor);
    assert.equal(response.status, 200);
    assert.deepEqual(new Uint8Array(await response.arrayBuffer()), bytes);
  }
  for (const actor of [supplierB, storeB, undefined]) {
    assert.ok([401, 403].includes((await media(old, actor)).status));
  }
  await denied(deleteObject(image(storeA)));
  await denied(deleteObject(image(supplierB)));
  await denied(uploadBytes(image(storeA), bytes, metadata));
  await denied(uploadBytes(image(supplierA), Uint8Array.of(), metadata));
  await uploadBytes(image(supplierA), bytes, metadata);
  await denied(listAll(ref(storeA.storage, 'product_images/' + id)));

  const replacement = Uint8Array.of(40, 50);
  await uploadBytes(image(supplierA, newer), replacement, metadata);
  await updateDoc(own, { imagePath: newer });
  await deleteObject(image(supplierA));
  assert.equal((await media(old, supplierA)).status, 404);
  assert.deepEqual(new Uint8Array(await (await media(newer, storeA)).arrayBuffer()), replacement);

  const folder = await listAll(ref(supplierA.storage, 'product_images/' + id));
  assert.deepEqual(folder.items.map((item) => item.fullPath), [newer]);
  await denied(deleteDoc(own));
  await denied(updateDoc(batchRef(storeA, id), { deleting: true }));
  await updateDoc(own, { deleting: true });
  await updateDoc(own, { deleting: true });
  await denied(updateDoc(own, { deleting: false }));
  await denied(updateDoc(own, { quantity: 12 }));
  await denied(uploadBytes(image(supplierA), bytes, metadata));
  await denied(uploadBytes(image(supplierA, newer), bytes, metadata));
  for (const item of folder.items) await deleteObject(item);
  assert.equal((await media(newer, storeA)).status, 404);
  await deleteDoc(own);
  assert.equal((await getDoc(own).catch((error) => error)).code, 'permission-denied');
  await denied(uploadBytes(image(supplierA), bytes, metadata));
});

test('profile whitelist prevents self-service activation and disabled account access', async () => {
  const profile = doc(supplierA.db, 'users', supplierA.uid);
  const id = 'validation-' + run;
  const disabledPath = 'product_images/' + id + '/' + 'c'.repeat(32);
  const image = ref(supplierA.storage, disabledPath);
  const metadata = { contentType: 'image/png' };
  await uploadBytes(image, Uint8Array.of(1), metadata);
  await updateDoc(profile, { fullName: 'المورّد', fcmTokens: ['device'] });
  await denied(updateDoc(profile, { isActive: false }));
  await denied(updateDoc(profile, { arbitrary: true }));
  await denied(updateDoc(profile, { role: 'store' }));
  const endpoint = 'http://127.0.0.1:8080/v1/projects/' + projectId +
    '/databases/(default)/documents/users/' + supplierA.uid + '?updateMask.fieldPaths=isActive';
  const result = await fetch(endpoint, {
    method: 'PATCH', headers: { Authorization: 'Bearer owner', 'Content-Type': 'application/json' },
    body: JSON.stringify({ fields: { isActive: { booleanValue: false } } }),
  });
  assert.equal(result.status, 200);
  assert.equal((await getDoc(profile)).data().isActive, false);
  await denied(updateDoc(profile, { isActive: true }));
  await denied(getDoc(batchRef(supplierA, id)));
  await denied(updateDoc(batchRef(supplierA, id), { quantity: 9 }));
  await denied(getDoc(inviteRef(supplierA, storeB.code)));
  await denied(uploadBytes(image, Uint8Array.of(1), metadata));
  assert.equal((await media(disabledPath, supplierA)).status, 403);
  assert.equal((await media(disabledPath, storeA)).status, 200);
  assert.equal((await getDoc(batchRef(storeA, id))).data().quantity, 8);
});
