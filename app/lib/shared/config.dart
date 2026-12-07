/// Feature switch.
/// false = Spark (free) plan: no Cloud Functions, no Firebase Storage.
///   - Roles come from `staff/{uid}.role` (read by rules + app).
///   - Photos upload to Cloudinary (free) using cloud name + unsigned preset from Admin › Settings.
///   - Pay on delivery only. Stock + profit handled by admin screens.
/// true  = Blaze plan with functions/index.js deployed (push, Paystack, server checks).
const bool kHasFunctions = false;
