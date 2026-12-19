/* Glimpse data repair (Firebase Admin SDK).
 *
 *   cd tools/repair && npm install
 *   export GOOGLE_APPLICATION_CREDENTIALS=/path/to/serviceAccountKey.json   # keep OUTSIDE the repo
 *   node repair_profiles.js           # dry run: only prints what would change
 *   node repair_profiles.js --apply   # writes the changes
 *
 * Why: accounts created by older versions can miss fields that newer versions
 * always write (display name, lowercase indexes, settings, ...). The app already
 * falls back gracefully and repairs the signed-in owner, but this script fixes
 * every account at once (including ones whose owner never logs in again) and
 * re-syncs the creator name stored on their posts.
 *
 * Safety:
 *  - Only missing/invalid fields are filled. Existing values are never overwritten
 *    (except derived lowercase indexes and post owner names, which must match).
 *  - A dry run is the default. Nothing is written without --apply.
 *  - A username reservation owned by another account is reported and skipped.
 */
const admin = require('firebase-admin');

admin.initializeApp();
const db = admin.firestore();
const auth = admin.auth();
const { Timestamp } = admin.firestore;

const APPLY = process.argv.includes('--apply');

const text = (v) => (typeof v === 'string' ? v : null);
const firstText = (values) => {
  for (const v of values) if (typeof v === 'string' && v.trim()) return v.trim();
  return null;
};
const map = (v) => (v && typeof v === 'object' && !Array.isArray(v) ? v : {});
const date = (v) => {
  if (!v) return null;
  if (v instanceof Timestamp) return v.toDate();
  if (v instanceof Date) return v;
  if (typeof v === 'string') { const d = new Date(v); return Number.isNaN(d.getTime()) ? null : d; }
  if (typeof v === 'number') return new Date(v);
  return null;
};

const SETTING_DEFAULTS = {
  pushEnabled: true,
  notifyOnSave: true,
  notifyOnFollow: true,
  defaultPrivate: false,
  searchable: true,
};

// Same keyword scheme as lib/core/utils/search_utils.dart (prefixes of 2..15 chars).
const tokenize = (s) => s.toLowerCase().split(/[^a-z0-9]+/).filter(Boolean);
function buildSearchKeywords(title, category, username) {
  const out = new Set();
  const addWord = (w) => {
    if (!w) return;
    const max = Math.min(w.length, 15);
    if (max < 2) { out.add(w); return; }
    for (let i = 2; i <= max; i++) out.add(w.substring(0, i));
  };
  tokenize(`${title} ${category} ${username}`).forEach(addWord);
  addWord(username.toLowerCase());
  return [...out];
}

async function repairUser(doc) {
  const uid = doc.id;
  const m = doc.data() || {};
  const username = firstText([m.username, m.usernameLower]);
  if (!username) {
    console.log(`SKIP users/${uid}: no username stored`);
    return { skipped: true };
  }
  const lower = username.toLowerCase();
  const displayName = firstText([m.displayName, m.display_name, m.name]) || username;
  const settings = map(m.settings);

  const patch = {};
  if (!firstText([m.displayName])) patch.displayName = displayName;
  if (text(m.displayNameLower) !== displayName.toLowerCase()) patch.displayNameLower = displayName.toLowerCase();
  if (typeof m.bio !== 'string') patch.bio = '';
  if (typeof m.photoUrl !== 'string') patch.photoUrl = '';
  if (typeof m.photoPublicId !== 'string') patch.photoPublicId = '';
  if (!Array.isArray(m.interests)) patch.interests = [];
  if (m.settings && typeof m.settings === 'object' && !Array.isArray(m.settings)) {
    for (const [key, fallback] of Object.entries(SETTING_DEFAULTS)) {
      if (typeof settings[key] !== 'boolean') patch[`settings.${key}`] = fallback;
    }
  } else {
    patch.settings = Object.fromEntries(
      Object.entries(SETTING_DEFAULTS).map(([k, fallback]) => [k, typeof settings[k] === 'boolean' ? settings[k] : fallback]));
  }
  if (!date(m.createdAt)) {
    try {
      const rec = await auth.getUser(uid);
      if (rec.metadata && rec.metadata.creationTime) patch.createdAt = Timestamp.fromDate(new Date(rec.metadata.creationTime));
    } catch (_) { /* Auth record gone: leave createdAt absent (the UI hides "Joined"). */ }
  }

  // The unique username reservation is the source of truth; never steal another's.
  const nameRef = db.doc(`usernames/${lower}`);
  const nameSnap = await nameRef.get();
  if (nameSnap.exists && nameSnap.data().uid !== uid) {
    console.log(`WARN @${username}: usernames/${lower} belongs to ${nameSnap.data().uid}, not ${uid}. Profile fixed, reservation untouched.`);
  }

  const usernamePatch = {};
  if (text(m.usernameLower) !== lower && (!nameSnap.exists || nameSnap.data().uid === uid)) {
    usernamePatch.usernameLower = lower;
  }
  let needsReservation = !nameSnap.exists;
  if (needsReservation) {
    // Never create a reservation that another profile already claims.
    const sameName = await db.collection('users').where('usernameLower', '==', lower).get();
    if (sameName.docs.some((d) => d.id !== uid)) {
      console.log(`WARN @${username}: another profile already uses this name, reservation not created.`);
      needsReservation = false;
    }
  }

  const posts = await db.collection('posts').where('ownerId', '==', uid).get();
  const postFixes = [];
  for (const p of posts.docs) {
    const pm = p.data() || {};
    if (pm.ownerUsername === username) continue;
    postFixes.push({
      ref: p.ref,
      data: {
        ownerUsername: username,
        searchKeywords: buildSearchKeywords(text(pm.title) || '', text(pm.category) || '', username),
      },
    });
  }

  const changes = Object.keys(patch).length + Object.keys(usernamePatch).length + postFixes.length + (needsReservation ? 1 : 0);
  if (!changes) return { unchanged: true };
  console.log(`users/${uid} @${username}: ${[
    Object.keys(patch).length ? `profile ${Object.keys(patch).join(', ')}` : '',
    Object.keys(usernamePatch).length ? 'usernameLower' : '',
    needsReservation ? 'username reservation' : '',
    postFixes.length ? `${postFixes.length} post owner name(s)` : '',
  ].filter(Boolean).join(' | ')}`);

  if (APPLY) {
    const userRef = db.doc(`users/${uid}`);
    if (Object.keys(patch).length) await userRef.update(patch);
    if (Object.keys(usernamePatch).length) await userRef.update(usernamePatch);
    for (let i = 0; i < postFixes.length; i += 400) {
      const batch = db.batch();
      for (const f of postFixes.slice(i, i + 400)) batch.update(f.ref, f.data);
      await batch.commit();
    }
    if (needsReservation) {
      await nameRef.set({ uid, username, createdAt: Timestamp.now() });
      console.log(`  created usernames/${lower}`);
    }
  }
  return { changed: true };
}

(async () => {
  if (!process.env.GOOGLE_APPLICATION_CREDENTIALS && !process.env.FIRESTORE_EMULATOR_HOST) {
    console.error('Set GOOGLE_APPLICATION_CREDENTIALS to the path of your service-account JSON (kept outside the repo).');
    process.exit(1);
  }
  console.log(APPLY ? 'Applying repairs...' : 'Dry run (pass --apply to write):');
  const users = await db.collection('users').get();
  const totals = { changed: 0, unchanged: 0, skipped: 0 };
  for (const doc of users.docs) {
    const r = await repairUser(doc);
    if (r.changed) totals.changed++;
    else if (r.skipped) totals.skipped++;
    else totals.unchanged++;
  }
  console.log(`\nDone. ${totals.changed} account(s) ${APPLY ? 'repaired' : 'to repair'}, ${totals.unchanged} already consistent, ${totals.skipped} skipped.`);
})().catch((e) => {
  console.error(e);
  process.exit(1);
});
