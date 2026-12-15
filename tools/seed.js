// Creates the settings document config/app (if missing) and makes ADMIN_PHONE an admin.
// Run from the functions folder (needs firebase-admin): cd functions && node ../tools/seed.js
// Uses GOOGLE_APPLICATION_CREDENTIALS + FIREBASE_PROJECT_ID.
const admin = require('firebase-admin');
admin.initializeApp({ projectId: process.env.FIREBASE_PROJECT_ID });
const db = admin.firestore();
(async () => {
  const ref = db.doc('config/app');
  const cur = await ref.get();
  const defaults = {
    commissionRate: 0.10, membershipFee: 30, trialDays: 90, creditLimit: 20, lowBalanceWarn: 15, weeklyDue: true, autoCompleteHours: 3,
    topUpWhish: process.env.TOPUP_WHISH || '71 875 628', topUpOmt: '', supportWhatsApp: process.env.SUPPORT_WHATSAPP || '96171875628',
  };
  if (!cur.exists) { await ref.set(defaults); console.log('Created config/app'); }
  else {
    const patch = {};
    if (process.env.TOPUP_WHISH) patch.topUpWhish = process.env.TOPUP_WHISH;
    if (process.env.SUPPORT_WHATSAPP) patch.supportWhatsApp = process.env.SUPPORT_WHATSAPP;
    if (Object.keys(patch).length) await ref.update(patch);
    console.log('config/app exists – left your settings as they are');
  }
  if (process.env.ADMIN_PHONE) {
    try {
      const u = await admin.auth().getUserByPhoneNumber(process.env.ADMIN_PHONE);
      await db.doc(`admins/${u.uid}`).set({ phone: process.env.ADMIN_PHONE, at: Date.now() });
      console.log('Admin set for', process.env.ADMIN_PHONE);
    } catch (e) {
      console.log('ADMIN_PHONE has not signed up in the app yet – sign up first, then run this workflow again.');
    }
  }
  process.exit(0);
})();
