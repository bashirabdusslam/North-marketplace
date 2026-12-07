// One-time seed: categories + store settings.  Run from firebase/functions after `npm install`:
//   GOOGLE_APPLICATION_CREDENTIALS=../serviceAccount.json node ../seed/seed.js
const admin = require('firebase-admin');
admin.initializeApp();
const db = admin.firestore();

(async () => {
  const cats = [
    ['sewing', 'Sewing Materials', 'content_cut'],
    ['ankara', 'Ankara', 'checkroom'],
    ['lace', 'Lace', 'auto_awesome'],
    ['shadda', 'Shadda', 'checkroom'],
    ['thread', 'Thread, Zips & Buttons', 'linear_scale'],
    ['kitchen', 'Kitchen & Home', 'kitchen'],
    ['pots', 'Pots', 'soup_kitchen'],
    ['blenders', 'Blenders', 'blender'],
    ['plates', 'Plates & Cups', 'restaurant'],
    ['flasks', 'Flasks & Coolers', 'local_drink'],
  ];
  const batch = db.batch();
  cats.forEach(([id, name, iconName], order) =>
    batch.set(db.doc(`categories/${id}`), { name, iconName, order, hidden: false }));
  batch.set(db.doc('settings/store'), {
    storeName: 'North Marketplace', whatsappNumber: '', payOnDelivery: true, currency: 'NGN',
    // Example fees — change in Admin › Settings
    deliveryFees: { 'Nassarawa': 1000, 'Fagge': 1000, 'Gwale': 1000, 'Tarauni': 1200, 'Kumbotso': 1500, 'Ungogo': 1500 },
  });
  batch.set(db.doc('stats/dashboard'), { productCount: 0, supplierCount: 0, orderCount: 0, expectedProfit: 0, profitCollected: 0 }, { merge: true });
  await batch.commit();
  console.log('Seeded.');
})();
