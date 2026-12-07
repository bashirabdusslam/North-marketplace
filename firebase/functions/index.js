// North Marketplace — Cloud Functions (2nd gen)
const { onDocumentCreated, onDocumentUpdated } = require('firebase-functions/v2/firestore');
const { onCall, onRequest, HttpsError } = require('firebase-functions/v2/https');
const crypto = require('crypto');

// Paystack secret key is saved by the admin in Admin > Settings > Payments.
// It lives in `secrets/paystack`, which no app (not even admin) can read; only Cloud Functions can.
async function paystackSecret() {
  const d = await db.doc('secrets/paystack').get();
  const key = d.exists ? d.get('secretKey') : '';
  if (!key) throw new HttpsError('failed-precondition', 'Paystack is not set up yet');
  return key;
}
const { setGlobalOptions } = require('firebase-functions/v2');
const admin = require('firebase-admin');

admin.initializeApp();
const db = admin.firestore();
const FieldValue = admin.firestore.FieldValue;

// Closest region to Nigeria with full Firestore support.
setGlobalOptions({ region: 'europe-west1', maxInstances: 10 });

const STATUS_TEXT = {
  picked_up: 'We have picked up your items from the shop.',
  out_for_delivery: 'Your order is on the way!',
  delivered_paid: 'Delivered. Thank you for shopping with North Marketplace!',
  cancelled: 'Your order was cancelled.',
};

const naira = (n) => '₦' + Number(n || 0).toLocaleString('en-NG');

async function tokensFor(collection, uids) {
  const tokens = [];
  for (const uid of uids) {
    const snap = await db.collection(collection).doc(uid).get();
    (snap.get('fcmTokens') || []).forEach((t) => tokens.push(t));
  }
  return tokens;
}

async function push(tokens, title, body, data = {}) {
  if (!tokens.length) return;
  const res = await admin.messaging().sendEachForMulticast({
    tokens, notification: { title, body }, data,
    android: { priority: 'high', notification: { channelId: 'orders' } },
    apns: { payload: { aps: { sound: 'default' } } },
  });
  return res;
}

async function staffUids(roles) {
  const snap = await db.collection('staff').where('role', 'in', roles).where('active', '==', true).get();
  return snap.docs.map((d) => d.id);
}

// ---------- New order: validate prices, number it, compute profit, reduce stock, alert admins ----------
exports.onOrderCreate = onDocumentCreated('orders/{orderId}', async (event) => {
  const ref = event.data.ref;
  const order = event.data.data();

  let subtotal = 0, costTotal = 0;
  const items = [];

  await db.runTransaction(async (tx) => {
    const counterRef = db.doc('stats/counters');
    const counter = await tx.get(counterRef);
    const settings = await tx.get(db.doc('settings/store'));

    const reads = [];
    for (const it of order.items) {
      reads.push(tx.get(db.doc(`products/${it.productId}`)));
      reads.push(tx.get(db.doc(`productPrivate/${it.productId}`)));
    }
    const snaps = await Promise.all(reads);

    order.items.forEach((it, i) => {
      const p = snaps[i * 2];
      const priv = snaps[i * 2 + 1];
      if (!p.exists || p.get('hidden')) throw new Error(`Product ${it.productId} unavailable`);
      const qty = Math.max(1, Math.min(99, parseInt(it.qty, 10) || 1));
      const flash = p.get('flashSale');
      const now = Date.now();
      const price = flash && flash.endsAt && flash.endsAt.toMillis() > now ? flash.price : p.get('price');
      subtotal += price * qty;
      costTotal += (priv.exists ? priv.get('costPrice') || 0 : 0) * qty;
      items.push({ productId: it.productId, name: p.get('name'), image: (p.get('images') || [])[0] || '', price, qty });
      tx.update(p.ref, { stock: FieldValue.increment(-qty) });
    });

    const fees = (settings.exists && settings.get('deliveryFees')) || {};
    const deliveryFee = fees[order.area] ?? 0;
    const orderNo = (counter.exists ? counter.get('orderNo') || 1000 : 1000) + 1;

    tx.set(counterRef, { orderNo }, { merge: true });
    tx.update(ref, {
      orderNo, items, subtotal, deliveryFee, total: subtotal + deliveryFee,
      priceVerified: true,
      paymentStatus: 'unpaid',
      statusHistory: [{ status: 'new', at: admin.firestore.Timestamp.now() }],
    });
    tx.set(db.doc(`orderPrivate/${ref.id}`), {
      costTotal, expectedProfit: subtotal - costTotal, profitCollected: 0,
    });
    tx.set(db.doc('stats/dashboard'), {
      orderCount: FieldValue.increment(1),
      expectedProfit: FieldValue.increment(subtotal - costTotal),
    }, { merge: true });
    tx.set(db.doc(`customers/${order.customerId}`), { orderCount: FieldValue.increment(1) }, { merge: true });
  }).catch(async (err) => {
    console.error(err);
    await ref.update({ status: 'cancelled', cancelReason: 'Item unavailable. We will call you.' });
  });

  const uids = await staffUids(['admin', 'manager']);
  const tokens = await tokensFor('staff', uids);
  await push(tokens, 'New order', `${order.customerName} · ${order.area} · ${naira(subtotal)}`, { orderId: ref.id });
});

// ---------- Status change: notify customer / rider, collect profit ----------
exports.onOrderUpdate = onDocumentUpdated('orders/{orderId}', async (event) => {
  const before = event.data.before.data();
  const after = event.data.after.data();
  const orderId = event.params.orderId;

  if (before.riderId !== after.riderId && after.riderId) {
    const t = await tokensFor('staff', [after.riderId]);
    await push(t, 'New delivery', `Order #${after.orderNo} · ${after.area} · collect ${naira(after.total)}`, { orderId });
  }

  if (before.status !== after.status) {
    const msg = STATUS_TEXT[after.status];
    if (msg) {
      const t = await tokensFor('customers', [after.customerId]);
      await push(t, `Order #${after.orderNo}`, msg, { orderId });
    }
    if (after.status === 'delivered_paid') {
      const priv = await db.doc(`orderPrivate/${orderId}`).get();
      const profit = priv.get('expectedProfit') || 0;
      await priv.ref.update({ profitCollected: profit });
      await db.doc('stats/dashboard').set({ profitCollected: FieldValue.increment(profit) }, { merge: true });
    }
    if (after.status === 'cancelled' && before.status !== 'cancelled') {
      // put stock back
      const batch = db.batch();
      (after.items || []).forEach((it) =>
        batch.update(db.doc(`products/${it.productId}`), { stock: FieldValue.increment(it.qty) }));
      const priv = await db.doc(`orderPrivate/${orderId}`).get();
      batch.set(db.doc('stats/dashboard'), {
        expectedProfit: FieldValue.increment(-(priv.get('expectedProfit') || 0)),
      }, { merge: true });
      await batch.commit();
    }
  }
});

// ---------- Admin: set staff role (custom claim) ----------
exports.setStaffRole = onCall(async (req) => {
  if (req.auth?.token?.role !== 'admin') throw new HttpsError('permission-denied', 'Admins only');
  const { uid, role, name, phone } = req.data;
  if (!['admin', 'manager', 'rider', null].includes(role)) throw new HttpsError('invalid-argument', 'Bad role');
  await admin.auth().setCustomUserClaims(uid, role ? { role } : {});
  await db.doc(`staff/${uid}`).set({ role, name, phone, active: !!role }, { merge: true });
  return { ok: true };
});

// ---------- Admin: broadcast push ----------
exports.sendBroadcast = onCall(async (req) => {
  if (req.auth?.token?.role !== 'admin') throw new HttpsError('permission-denied', 'Admins only');
  const { title, body, customerId, link } = req.data;
  if (customerId) {
    await push(await tokensFor('customers', [customerId]), title, body, { link: link || '' });
  } else {
    await admin.messaging().send({ topic: 'all_customers', notification: { title, body }, data: { link: link || '' } });
  }
  await db.collection('notifications').add({
    title, body, audience: customerId || 'all', sentBy: req.auth.uid, sentAt: FieldValue.serverTimestamp(),
  });
  return { ok: true };
});

// ---------- Admin: bulk price change ----------
exports.bulkPriceChange = onCall(async (req) => {
  if (req.auth?.token?.role !== 'admin') throw new HttpsError('permission-denied', 'Admins only');
  const { productIds, mode, value } = req.data; // mode: 'percent' | 'amount'
  const batch = db.batch();
  for (const id of productIds.slice(0, 400)) {
    const p = await db.doc(`products/${id}`).get();
    const old = p.get('price') || 0;
    const price = Math.round(mode === 'percent' ? old * (1 + value / 100) : old + value);
    batch.update(p.ref, { price, updatedAt: FieldValue.serverTimestamp() });
  }
  await batch.commit();
  return { ok: true, count: Math.min(productIds.length, 400) };
});

// ---------- One-time bootstrap: make the very first admin ----------
// Call once from the admin web while signed in; works only while no admin exists.
exports.claimFirstAdmin = onCall(async (req) => {
  if (!req.auth) throw new HttpsError('unauthenticated', 'Sign in first');
  const existing = await db.collection('staff').where('role', '==', 'admin').limit(1).get();
  if (!existing.empty) throw new HttpsError('failed-precondition', 'Admin already exists');
  await admin.auth().setCustomUserClaims(req.auth.uid, { role: 'admin' });
  await db.doc(`staff/${req.auth.uid}`).set({ role: 'admin', active: true, email: req.auth.token.email || '' });
  return { ok: true };
});

// ---------- Paystack: start online payment for an order ----------
// Customer app calls this after the order is created and price-verified; it returns a Paystack checkout URL.
exports.paystackInit = onCall(async (req) => {
  const SECRET = await paystackSecret();
  if (!req.auth) throw new HttpsError('unauthenticated', 'Sign in first');
  const { orderId, email } = req.data;
  const snap = await db.doc(`orders/${orderId}`).get();
  if (!snap.exists || snap.get('customerId') !== req.auth.uid) throw new HttpsError('not-found', 'Order not found');
  if (!snap.get('priceVerified')) throw new HttpsError('failed-precondition', 'Order still processing, try again');
  if (snap.get('paymentStatus') === 'paid') throw new HttpsError('already-exists', 'Already paid');
  const total = snap.get('total');
  const res = await fetch('https://api.paystack.co/transaction/initialize', {
    method: 'POST',
    headers: { Authorization: `Bearer ${SECRET}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({
      // Paystack needs an email; customers without one get a placeholder built from their phone.
      email: email || `${String(snap.get('phone')).replace(/[^0-9]/g, '')}@customers.northmarketplace.app`,
      amount: total * 100, // kobo
      currency: 'NGN',
      reference: `${orderId}-${Date.now()}`,
      metadata: { orderId, orderNo: snap.get('orderNo') },
    }),
  });
  const body = await res.json();
  if (!body.status) throw new HttpsError('internal', body.message || 'Paystack error');
  await snap.ref.update({ paymentMethod: 'paystack', paystackReference: body.data.reference });
  return { url: body.data.authorization_url, reference: body.data.reference };
});

// ---------- Paystack webhook: marks the order paid (set this URL in Paystack dashboard > Settings > API Keys & Webhooks) ----------
exports.paystackWebhook = onRequest(async (req, res) => {
  let SECRET;
  try { SECRET = await paystackSecret(); } catch (_) { return res.status(503).send('not configured'); }
  const hash = crypto.createHmac('sha512', SECRET).update(req.rawBody).digest('hex');
  if (hash !== req.get('x-paystack-signature')) return res.status(401).send('bad signature');
  const ev = req.body;
  if (ev.event === 'charge.success') {
    const orderId = ev.data?.metadata?.orderId;
    if (orderId) {
      const ref = db.doc(`orders/${orderId}`);
      const snap = await ref.get();
      if (snap.exists && ev.data.amount >= snap.get('total') * 100 && snap.get('paymentStatus') !== 'paid') {
        await ref.update({
          paymentStatus: 'paid', paymentMethod: 'paystack', paidAmount: ev.data.amount / 100,
          paystackReference: ev.data.reference, paidAt: FieldValue.serverTimestamp(),
        });
        const t = await tokensFor('customers', [snap.get('customerId')]);
        await push(t, `Order #${snap.get('orderNo')}`, 'Payment received. Thank you!', { orderId });
        const staff = await tokensFor('staff', await staffUids(['admin', 'manager']));
        await push(staff, 'Paid online', `Order #${snap.get('orderNo')} · ${naira(ev.data.amount / 100)} via Paystack`, { orderId });
      }
    }
  }
  res.sendStatus(200);
});

// ---------- Admin: save Paystack keys (Admin > Settings > Payments) ----------
exports.savePaystackKeys = onCall(async (req) => {
  if (req.auth?.token?.role !== 'admin') throw new HttpsError('permission-denied', 'Admins only');
  const { secretKey, publicKey, enabled } = req.data;
  const settings = db.doc('settings/store');

  if (secretKey) {
    if (!/^sk_(live|test)_[A-Za-z0-9]+$/.test(secretKey)) throw new HttpsError('invalid-argument', 'Secret key must start with sk_live_ or sk_test_');
    if (publicKey && !/^pk_(live|test)_[A-Za-z0-9]+$/.test(publicKey)) throw new HttpsError('invalid-argument', 'Public key must start with pk_live_ or pk_test_');
    // Check the key really works before saving it.
    const r = await fetch('https://api.paystack.co/transaction?perPage=1', { headers: { Authorization: `Bearer ${secretKey}` } });
    if (r.status === 401) throw new HttpsError('invalid-argument', 'Paystack rejected this secret key');
    await db.doc('secrets/paystack').set({ secretKey, updatedAt: FieldValue.serverTimestamp(), updatedBy: req.auth.uid });
    await settings.set({
      paystackMode: secretKey.startsWith('sk_live_') ? 'live' : 'test',
      paystackKeyLast4: secretKey.slice(-4),
      ...(publicKey ? { paystackPublicKey: publicKey } : {}),
      paystackEnabled: enabled !== false,
    }, { merge: true });
  } else if (typeof enabled === 'boolean') {
    const has = (await db.doc('secrets/paystack').get()).exists;
    if (enabled && !has) throw new HttpsError('failed-precondition', 'Save a secret key first');
    await settings.set({ paystackEnabled: enabled }, { merge: true });
  }
  return { ok: true };
});
