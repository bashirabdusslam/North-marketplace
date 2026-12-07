# North Marketplace — Build Plan

Middleman marketplace in Kano, Nigeria. The team buys from market shops slightly below market price,
lists items at market price, advertises (WhatsApp share), delivers, and the buyer pays on delivery
(cash or transfer). Shops never post themselves.

## 1. Architecture

```
┌──────────────────────────┐     ┌──────────────────────────┐
│ Flutter app (one codebase)│     │ Admin web (Flutter Web)   │
│  • Customer (Android/iOS) │     │  lib/main_admin.dart      │
│  • Rider mode (same app,  │     │  hosted on Firebase       │
│    unlocked by role)      │     │  Hosting                  │
└────────────┬─────────────┘     └────────────┬─────────────┘
             │  Firebase SDKs                  │
┌────────────▼─────────────────────────────────▼─────────────┐
│ Firebase                                                    │
│  Auth (anonymous→phone for customers, email for staff)       │
│  Firestore (data)  ·  Storage (product/banner images)        │
│  Cloud Functions (order numbers, stock, profit, FCM pushes)  │
│  Cloud Messaging (push)  ·  Hosting (admin web)              │
└─────────────────────────────────────────────────────────────┘
```

- **One Flutter project, two entrypoints**: `lib/main.dart` (customer + rider, mobile) and
  `lib/main_admin.dart` (admin web). Shared models/services in `lib/shared/`.
- **State management**: Riverpod. **Routing**: go_router.
- **Riders** use the same mobile app: after staff login with role `rider`, a "My deliveries" tab appears.
  (Can be split into a separate app later without data changes.)
- **Staff roles** are stored as Firebase Auth **custom claims** (`role: admin | manager | rider`),
  set by a Cloud Function that only admins can call. Rules trust claims, not client data.
- **Secret business data** (cost price, supplier shop/phone/location) lives in a separate
  admin-only collection `productPrivate/{productId}` so customers can never read it.

## 2. Firestore data model

| Collection | Doc | Key fields | Who reads / writes |
|---|---|---|---|
| `categories` | `{categoryId}` | name, iconName, order, hidden | public read (non-hidden) / admin |
| `products` | `{productId}` | name, description, categoryId, price (selling, ₦), oldPrice, images[], stock, featured, hidden, flashSale{price, endsAt}, createdAt, updatedAt, searchKeywords[] | public read (non-hidden) / admin, manager |
| `productPrivate` | `{productId}` | costPrice, supplierId, supplierShop, supplierPhone, marketLocation, margin | admin only |
| `suppliers` | `{supplierId}` | shopName, ownerName, phone, market (e.g. Kantin Kwari, Sabon Gari, Singer), notes | admin only |
| `customers` | `{uid}` | name, phone, area, address, landmark, fcmTokens[], createdAt, orderCount | owner / admin, manager |
| `orders` | `{orderId}` | orderNo, customerId, customerName, phone, area, address, landmark, items[{productId, name, price, qty, image}], subtotal, deliveryFee, total, paymentMethod (cash/transfer), status, riderId, riderName, statusHistory[], createdAt | customer creates own & reads own; admin/manager all; rider reads/updates assigned |
| `orderPrivate` | `{orderId}` | costTotal, expectedProfit, profitCollected (set when Delivered & paid) | admin only (written by Functions) |
| `promotions` | `{promoId}` | type (banner/flash), title, imageUrl, link (category/product), active, order, startsAt, endsAt | public read / admin |
| `staff` | `{uid}` | name, phone, email, role, active, fcmTokens[] | admin; staff read own |
| `notifications` | `{id}` | title, body, audience (all/area/customer), sentAt, sentBy | admin |
| `settings` | `store` | storeName, whatsappNumber, payOnDelivery, deliveryFees{area: fee}, currency "NGN" | public read / admin |
| `stats` | `dashboard` | productCount, supplierCount, orderCount, expectedProfit, profitCollected | admin (Functions keep counters) |

**Order status flow**: `new → picked_up → out_for_delivery → delivered_paid` (+ `cancelled`).

## 3. Security rules approach
- Deny everything by default.
- `isAdmin()`, `isManager()`, `isRider()` read `request.auth.token.role`.
- Customers: read public catalog; create an order only for themselves with status `new`, and
  prices are re-checked by a Cloud Function (`onOrderCreate`) against real product prices, so a
  tampered app cannot change prices.
- Riders: read only orders where `riderId == uid`; can only change `status` forward
  (`picked_up`, `out_for_delivery`, `delivered_paid`).
- `productPrivate`, `suppliers`, `orderPrivate`, `stats`: admin only.
- Storage: images public read; writes only by admin/manager, images only, < 5 MB.
Files: `firebase/firestore.rules`, `firebase/storage.rules`.

## 4. Notification flows (Cloud Functions + FCM)
| Trigger | Function | Push to |
|---|---|---|
| New order created | `onOrderCreate` | all admins & managers: "New order #1024 — ₦25,000, Gyadi-Gyadi" ; also validates prices, sets order number, computes profit into `orderPrivate`, reduces stock |
| Status changed | `onOrderUpdate` | customer: "Your order is out for delivery" etc. Rider: when assigned. On `delivered_paid` adds profit to `stats.profitCollected` |
| Admin composer | `sendBroadcast` (callable, admin only) | topic `all_customers` or a single customer |
| Flash sale starts | admin composer (manual) for now |
| Set staff role | `setStaffRole` (callable, admin only) | sets custom claim |

Devices save their FCM token to `customers/{uid}.fcmTokens` or `staff/{uid}.fcmTokens`; all customers
also subscribe to topic `all_customers`.

## 5. Screens

**Customer app (Android/iPhone)**
1. Splash / onboarding (pick area in Kano)
2. Home: search bar, banner carousel, category chips, flash sale row, featured, new arrivals
3. Category listing (filter/sort by price)
4. Search results
5. Product detail (image gallery, price, old price, stock, Add to cart, Share on WhatsApp, Ask on WhatsApp)
6. Cart
7. Checkout (name, phone, area → delivery fee, address, landmark, cash/transfer) → Place order
8. Order success
9. My orders + order tracking timeline
10. Profile (name, phone, address), Contact us (WhatsApp)

**Rider (same app, staff login)**
1. Staff login
2. My deliveries list (assigned, today)
3. Delivery detail: customer phone (tap to call), address/landmark, items, total to collect,
   buttons: Picked up → Out for delivery → Delivered & paid

**Admin web**
1. Login
2. Dashboard: products, suppliers, orders, expected profit, profit collected, recent orders
3. Products: table, add/edit (incl. supplier shop/phone/market, cost & selling price, stock, margin
   auto-calculated), delete, hide, feature, bulk price change (% or ₦)
4. Categories: add/rename/delete/reorder (drag)/icon/hide
5. Suppliers list + add/edit
6. Orders board (Kanban by status), assign rider, order detail
7. Customers list
8. Promotions: banner slides, flash sales
9. Push notification composer
10. Settings: store name, WhatsApp number, pay on delivery, delivery fee per area
11. Staff: invite, set role (Admin, Order manager, Delivery rider), deactivate

## 6. Phases
- [x] Phase 0 — Plan, data model, rules, functions skeleton, Flutter scaffold (this delivery)
- [ ] Phase 1 — Bashir creates Firebase project + installs tools; we connect app (`flutterfire configure`)
- [ ] Phase 2 — Customer catalog: home, categories, product detail, cart, checkout, orders
- [ ] Phase 3 — Admin web: products, categories, suppliers, orders board, settings
- [ ] Phase 4 — Rider mode, push notifications end-to-end
- [ ] Phase 5 — Promotions, broadcast composer, dashboard stats, WhatsApp sharing deep links
- [ ] Phase 6 — Testing with real products, Play Store + App Store release, admin on Hosting

## 6b. Payments (two options at checkout)
1. **Pay now with Paystack** (card, bank transfer, USSD): app creates the order, server verifies prices,
   callable `paystackInit` returns a Paystack checkout URL (amount = server total, in kobo).
   `paystackWebhook` (HTTPS, HMAC-SHA512 verified) sets `paymentStatus: paid` and pushes to customer + admins.
   Rider sees "Already paid, collect ₦0".
2. **Pay on delivery** (cash or transfer to rider).
Admin enters Paystack keys in **Admin › Settings › Payments**. Callable `savePaystackKeys` checks the key with Paystack, stores it in `secrets/paystack` (Functions-only, unreadable by any app), and shows only mode + last 4 digits. The page also shows the webhook URL to paste into Paystack. The Paystack option appears at checkout only when enabled.
Customers can also pay later from My orders ("Pay now with Paystack").

## 7. Costs to know
- Paystack fee (local cards): 1.5% + ₦100 (₦100 waived under ₦2,500), capped at ₦2,000 per transaction. Check paystack.com/pricing.
- Firebase **Blaze (pay-as-you-go)** plan is required for Cloud Functions. At small scale the cost is
  usually ₦0–few thousand/month, but a card must be on file. Set a budget alert.
- Google Play developer account: one-time $25. Apple developer: $99/year (needs a Mac to build iOS).


## Update 2026-12-07: running on Spark (free) first
Blaze upgrade failed (Google billing error OR_BACR2_59). App now runs without Functions/Storage behind `kHasFunctions=false`: roles from `staff` docs, first-admin bootstrap via rules, Cloudinary photos, client-side order code, stock on rider assignment, dashboard computed in admin, price check on board, pay on delivery only. Switch to Blaze later without rewriting.

## Update 2026-12-07 (later): admin + app polish
- Admin web is mobile-first: bottom bar (Dashboard, Orders, Products, Categories, More) on phones, rail on desktop.
- All admin pages built: Categories (reorder/hide/icon), Suppliers (saved + from products), Customers (from orders),
  Orders (status tabs, assign rider, call), Promotions (banner slides with link), Staff (invite by email / add by UID),
  Settings (store, delivery fees, Cloudinary, starter data, Import starter products).
- Starter products live in `app/assets/starter_products.json`; photos in `app/web/products/` (served at /products/<file>).
- App queries need no composite indexes (sorting on device).
- Rules: managers can read `staff`; new `staffInvites/{email}` collection (manager/rider invites only).
