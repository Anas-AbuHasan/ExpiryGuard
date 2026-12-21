import assert from 'node:assert/strict';
import { createReadStream, existsSync } from 'node:fs';
import { createServer } from 'node:http';
import { extname, resolve, sep } from 'node:path';
import { randomUUID } from 'node:crypto';
import { test } from 'node:test';
import { chromium } from 'playwright-core';

const root = resolve('..', '..', 'build', 'web-emulator');
const products = 'حليب الاختبار';
const type = {
  '.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json',
  '.wasm': 'application/wasm', '.png': 'image/png', '.otf': 'font/otf',
  '.ttf': 'font/ttf',
};
const tab = (page, name) => page.getByRole('tab', { name, exact: true });
const button = (page, name) => page.getByRole('button', { name, exact: true });
const text = (page, value) => page.getByText(value, { exact: true }).or(page.locator('flt-semantics[aria-label=' + JSON.stringify(value) + ']'));
const waitFor = (locator) => locator.waitFor({ state: 'visible', timeout: 15000 });

async function startServer() {
  assert.ok(existsSync(resolve(root, 'index.html')), 'Build build/web-emulator first');
  const server = createServer((request, response) => {
    const pathname = new URL(request.url, 'http://localhost').pathname;
    const file = resolve(root, '.' + (pathname === '/' ? '/index.html' : pathname));
    if (!file.startsWith(root + sep) || !existsSync(file)) {
      response.writeHead(404).end();
      return;
    }
    response.writeHead(200, { 'Content-Type': type[extname(file)] ?? 'application/octet-stream' });
    createReadStream(file).pipe(response);
  });
  await new Promise((ready) => server.listen(0, '127.0.0.1', ready));
  return server;
}

async function input(page, label, value) {
  const field = page.getByRole('textbox', { name: label, exact: true });
  await page.bringToFront();
  await waitFor(field);
  for (let attempt = 0; attempt < 3; attempt++) {
    await field.focus();
    await page.keyboard.press('ControlOrMeta+A');
    await page.keyboard.insertText(value);
    if (await field.inputValue() === value) return;
    await field.fill(value);
    if (await field.inputValue() === value) return;
  }
  assert.equal(await field.inputValue(), value);
}

async function activate(page, url) {
  await page.goto(url);
  await page.addStyleTag({ content: '.firebase-emulator-warning { pointer-events: none; }' });
  const placeholder = page.locator('flt-semantics-placeholder');
  await placeholder.waitFor({ state: 'attached', timeout: 30000 });
  await placeholder.evaluate((node) => node.click());
  await waitFor(button(page, 'إنشاء حساب'));
}

async function register(page, role, email, store) {
  await button(page, 'إنشاء حساب').click();
  if (store) await page.getByRole('checkbox', { name: role, exact: true }).click();
  await input(page, 'الاسم الكامل', store ? 'صاحب المتجر التجريبي' : 'المورد التجريبي');
  if (store) await input(page, 'اسم المتجر', store);
  await input(page, 'البريد الإلكتروني', email);
  await input(page, 'كلمة المرور', 'test-password');
  await input(page, 'تأكيد كلمة المرور', 'test-password');
  await button(page, 'إنشاء حساب').click();
  await waitFor(tab(page, store ? 'المنتجات' : 'منتجاتي'));
}

async function invitationFor(email) {
  const signIn = await fetch('http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=demo-key', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password: 'test-password', returnSecureToken: true }),
  });
  assert.equal(signIn.status, 200);
  const { localId, idToken } = await signIn.json();
  const store = await fetch('http://127.0.0.1:8080/v1/projects/demo-expiryguard/databases/(default)/documents/stores/' + localId, {
    headers: { Authorization: 'Bearer ' + idToken },
  });
  assert.equal(store.status, 200, await store.clone().text());
  return (await store.json()).fields.invitationCode.stringValue;
}

function dateInHebron(offset) {
  const parts = new Intl.DateTimeFormat('en-CA', { timeZone: 'Asia/Hebron',
    year: 'numeric', month: '2-digit', day: '2-digit' }).formatToParts();
  const fields = Object.fromEntries(parts.map(({ type, value }) => [type, value]));
  const utc = new Date(Date.UTC(+fields.year, +fields.month - 1, +fields.day + offset));
  return utc;
}

async function pickDate(page, label, date) {
  await page.getByRole('button', { name: new RegExp('^' + label) }).click();
  const today = dateInHebron(0);
  const monthStep = (date.getUTCFullYear() - today.getUTCFullYear()) * 12
    + date.getUTCMonth() - today.getUTCMonth();
  if (monthStep !== 0) {
    await button(page, monthStep > 0 ? 'الشهر التالي' : 'الشهر السابق').click();
  }
  const day = date.getUTCDate();
  const localized = new Intl.NumberFormat('ar', { numberingSystem: 'arab' }).format(day);
  await page.getByRole('button', { name: new RegExp('^(?:' + day + '|' + localized + '),') }).click();
  await button(page, 'تأكيد').click();
  await waitFor(page.getByRole('button', { name: new RegExp('^' + label + ' ' + day + ' ') }));

}

async function addBatch(page, quantity, expiryOffset, withImage = false) {
  await button(page, 'إضافة منتج').first().click();
  if (withImage) {
    const png = await page.evaluate(() => document.createElement('canvas')
      .toDataURL('image/png').split(',')[1]);
    const fileChooser = page.waitForEvent('filechooser');
    await button(page, 'إضافة صورة').click();
    await (await fileChooser).setFiles({
      name: 'product.png', mimeType: 'image/png', buffer: Buffer.from(png, 'base64'),
    });
    await waitFor(button(page, 'تغيير الصورة'));
  }
  await input(page, 'اسم المنتج', products);
  await pickDate(page, 'تاريخ الإنتاج', dateInHebron(-1));
  await pickDate(page, 'تاريخ الانتهاء', dateInHebron(expiryOffset));
  await input(page, 'الكمية', String(quantity));
  await button(page, 'حفظ المنتج').click();
  await waitFor(page.getByRole('group', { name: new RegExp('^' + products + '.*الكمية: ' + quantity) }));
}

test('Arabic mobile store invite, two batches, expiry ordering and live quantity edit', { timeout: 180000 }, async () => {
  const server = await startServer();
  const url = 'http://127.0.0.1:' + server.address().port;
  let browser;
  let store;
  let supplier;
  try {
    browser = await chromium.launch(process.env.CHROME_BIN
      ? { executablePath: process.env.CHROME_BIN }
      : { channel: 'chrome' });
    const mobile = { viewport: { width: 390, height: 844 }, isMobile: true,
      hasTouch: true, locale: 'ar', timezoneId: 'Asia/Hebron' };
    store = await browser.newPage(mobile);
    supplier = await browser.newPage(mobile);
    for (const page of [store, supplier]) {
      page.setDefaultTimeout(10000);
      page.on('pageerror', (error) => console.error(error.message));
    }

    const run = randomUUID().slice(0, 8);
    await activate(store, url);
    await register(store, 'صاحب متجر', 'store-' + run + '@example.com', 'متجر الاختبار');
    const code = await invitationFor('store-' + run + '@example.com');
    assert.match(code, /^[A-HJ-NP-Z2-9]{8}$/);

    await activate(supplier, url);
    await register(supplier, 'مورّد', 'supplier-' + run + '@example.com');
    await tab(supplier, 'متاجري').click();
    await button(supplier, 'ربط متجر').first().click();
    await input(supplier, 'كود الدعوة XXXX-XXXX', code);
    await button(supplier, 'ربط').click();
    await waitFor(supplier.getByText(/متجر الاختبار/).first());
    await tab(supplier, 'منتجاتي').click();

    const imageResponse = store.waitForResponse((response) => {
      const url = new URL(response.url());
      return url.port === '9199' && url.searchParams.get('alt') === 'media';
    }, { timeout: 30000 });
    // Handle an early rejection until we reach the assertion below.
    imageResponse.catch(() => {});
    await addBatch(supplier, 22, 6, true);
    const image = await imageResponse;
    assert.equal(image.status(), 200);
    assert.ok(!new URL(image.url()).searchParams.has('token'));
    assert.match((await image.request().allHeaders()).authorization, /^Firebase /);
    await addBatch(supplier, 11, 2);
    await tab(store, 'المنتجات').click();
    const storeBatches = store.getByRole('button', { name: new RegExp('^' + products) });
    await waitFor(storeBatches.nth(1));
    assert.equal(await storeBatches.count(), 2);
    assert.match(await storeBatches.first().ariaSnapshot(), /الكمية: 11/);
    assert.match(await storeBatches.last().ariaSnapshot(), /الكمية: 22/);

    const productsBox = await tab(store, 'المنتجات').boundingBox();
    const alertsBox = await tab(store, 'التنبيهات').boundingBox();
    assert.ok(productsBox.x > alertsBox.x, 'Mobile navigation is RTL');
    await tab(store, 'التنبيهات').click();
    const urgent = store.getByRole('button', { name: new RegExp('^ستنتهي صلاحية ' + products + ' بعد يومان') });
    const later = store.getByRole('button', { name: new RegExp('^ستنتهي صلاحية ' + products + ' بعد 6 أيام') });
    await waitFor(urgent);
    await waitFor(later);
    assert.ok((await urgent.boundingBox()).y < (await later.boundingBox()).y);
    await waitFor(text(store, 'عاجل (1)'));
    await waitFor(text(store, 'قارب على الانتهاء (1)'));

    const nearBatch = supplier.getByRole('group', { name: new RegExp('^' + products + '.*الكمية: 11') });
    await button(nearBatch, 'عرض القائمة').click();
    await supplier.getByRole('menuitem', { name: 'تعديل' }).or(supplier.getByText('تعديل', { exact: true })).first().click();
    await input(supplier, 'الكمية', '33');
    await button(supplier, 'حفظ').click();
    const updated = store.getByRole('button', { name: /الكمية: 33/ });
    await waitFor(updated);
    assert.ok((await updated.boundingBox()).y < (await later.boundingBox()).y);
    console.log('Verified two batches, Arabic RTL, expiry labels and live quantity update.');
  } catch (error) {
    for (const [name, page] of [['store', store], ['supplier', supplier]]) {
      if (!page) continue;
      console.error(name + ': ' + await page.locator('body').ariaSnapshot().catch(() => 'unavailable'));
      console.error(await page.locator('flt-semantics[aria-label]').evaluateAll((nodes) => nodes.map((node) => node.getAttribute('aria-label'))).catch(() => []));
      await page.screenshot({ path: resolve(root, '..', 'mobile-' + name + '-failure.png') }).catch(() => {});
    }
    throw error;
  } finally {
    await browser?.close();
    server.closeAllConnections();
    await new Promise((closed) => server.close(closed));
  }
});
