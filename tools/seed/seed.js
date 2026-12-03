/* Glimpse development seed (Firebase Admin SDK).
 *
 *   export GOOGLE_APPLICATION_CREDENTIALS=/path/to/serviceAccountKey.json   # keep OUTSIDE the repo
 *   node seed.js            # create / refresh the demo accounts and their content
 *   node seed.js --remove   # delete ONLY the demo accounts and their content
 *
 * Safety:
 *  - Authentication users are created with the Admin SDK, never from the Flutter app.
 *  - Only accounts flagged `isDemo: true` are ever updated or removed. If an email or username is already
 *    used by a real account, that demo account is skipped and nothing of the real one is touched.
 *  - Demo post ids are deterministic (demo_<username>_<n>), so re-running refreshes them instead of duplicating.
 *  - Optional: set CLOUDINARY_URL=cloudinary://KEY:SECRET@CLOUD to re-host the sample images in YOUR Cloudinary
 *    account (the secret is used only by this script, on your machine). Without it, stable placeholder
 *    photos from picsum.photos are used.
 */
const admin = require('firebase-admin');

admin.initializeApp();
const db = admin.firestore();
const auth = admin.auth();
const { FieldValue, Timestamp } = admin.firestore;

const PASSWORD = process.env.DEMO_PASSWORD || 'Glimpse#Demo2026';
const EMAIL_DOMAIN = 'glimpse-demo.test';

// [title, description, category, picsum id, height, visibility]
const USERS = [
  {
    username: 'mia_travels', displayName: 'Mia Santos', avatar: 64,
    bio: 'Chasing sunsets and street food across Southeast Asia.', interests: ['Travel', 'Food', 'Photography'],
    posts: [
      ['Golden hour over the rice terraces', 'Caught the last light after a long morning hike.', 'Travel', 10, 1000, 'public'],
      ['Island hopping day one', 'Clear water, empty beach, no schedule.', 'Travel', 15, 800, 'public'],
      ['Night market noodles', 'Smoky, spicy and worth the queue.', 'Food', 20, 900, 'public'],
      ['Old town alleyway', 'Early morning before the crowds arrive.', 'Photography', 29, 1000, 'public'],
      ['Trip planning board (draft)', 'Private notes for the next trip.', 'Travel', 37, 800, 'private'],
    ],
  },
  {
    username: 'leo.frames', displayName: 'Leo Ramirez', avatar: 91,
    bio: 'Street and landscape photographer. Film when I can.', interests: ['Photography', 'Nature', 'Art'],
    posts: [
      ['Fog on the ridge', 'Waited an hour for the fog to lift.', 'Nature', 28, 1000, 'public'],
      ['Long exposure at the pier', 'Thirty seconds, tripod, and a lot of patience.', 'Photography', 43, 800, 'public'],
      ['Window light portrait', 'One window, one reflector, nothing else.', 'Photography', 22, 900, 'public'],
      ['Concrete and shadow', 'Geometry in an ordinary car park.', 'Art', 49, 1000, 'public'],
      ['Unedited contact sheet', 'Private reference set.', 'Photography', 54, 800, 'private'],
    ],
  },
  {
    username: 'ava.interiors', displayName: 'Ava Lim', avatar: 65,
    bio: 'Small-space interiors, warm neutrals and plants.', interests: ['Interior Design', 'Art'],
    posts: [
      ['Reading corner makeover', 'An armchair, a lamp and a plant.', 'Interior Design', 42, 900, 'public'],
      ['Warm neutral living room', 'Linen, oak and soft light.', 'Interior Design', 24, 800, 'public'],
      ['Gallery wall in progress', 'Mixing prints and small paintings.', 'Art', 36, 1000, 'public'],
      ['Kitchen shelf styling', 'Open shelves that still feel calm.', 'Interior Design', 30, 800, 'public'],
      ['Moodboard (private)', 'Ideas I am not ready to share.', 'Interior Design', 60, 900, 'private'],
    ],
  },
  {
    username: 'kai_outdoors', displayName: 'Kai Mercado', avatar: 177,
    bio: 'Trail notes, camp coffee and mountain light.', interests: ['Nature', 'Travel'],
    posts: [
      ['Summit sunrise', 'Worth every cold step up.', 'Nature', 11, 1000, 'public'],
      ['Lake reflection', 'Perfectly still for about two minutes.', 'Nature', 16, 800, 'public'],
      ['Forest trail after rain', 'Everything smells green.', 'Nature', 17, 900, 'public'],
      ['Camp breakfast', 'Coffee tastes better up here.', 'Food', 18, 800, 'public'],
      ['Route notes (private)', 'Personal map notes.', 'Travel', 57, 800, 'private'],
    ],
  },
  {
    // Has "Appear in search" turned OFF: should NOT be found by people search, but public posts still show.
    username: 'theo_hidden', displayName: 'Theo Park', avatar: 338, searchable: false,
    bio: 'Prefers to stay off the people search. Public posts only.', interests: ['Art', 'Fashion'],
    posts: [
      ['Studio ink sketches', 'Morning warm-up drawings.', 'Art', 53, 1000, 'public'],
      ['Layered autumn look', 'Texture over colour.', 'Fashion', 58, 900, 'public'],
      ['Thrift find of the week', 'A jacket with a story.', 'Fashion', 59, 800, 'public'],
      ['Sketchbook page (private)', 'Not for sharing.', 'Art', 50, 800, 'private'],
    ],
  },
];

const lower = (s) => s.toLowerCase();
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

let cloudinary = null;
if (process.env.CLOUDINARY_URL) {
  cloudinary = require('cloudinary').v2; // reads CLOUDINARY_URL itself
}
async function imageFor(sourceUrl, publicId, folder) {
  if (!cloudinary) return { url: sourceUrl, publicId: '' };
  const r = await cloudinary.uploader.upload(sourceUrl, { folder, public_id: publicId, overwrite: false });
  return { url: r.secure_url, publicId: r.public_id };
}

async function removeDemo() {
  for (const u of USERS) {
    const email = `${lower(u.username).replace(/[^a-z0-9]/g, '')}@${EMAIL_DOMAIN}`;
    let rec;
    try { rec = await auth.getUserByEmail(email); } catch (_) { continue; }
    const ref = db.doc(`users/${rec.uid}`);
    const snap = await ref.get();
    if (!snap.exists || snap.data().isDemo !== true) { console.log(`skip ${email}: not a demo account`); continue; }
    const posts = await db.collection('posts').where('ownerId', '==', rec.uid).get();
    for (const p of posts.docs) await p.ref.delete();
    await db.recursiveDelete(ref);
    await db.doc(`usernames/${lower(u.username)}`).delete().catch(() => {});
    await auth.deleteUser(rec.uid);
    console.log(`removed ${u.username}`);
  }
}

async function seed() {
  const created = []; // { def, uid, posts: [{id, ...}] }

  for (const u of USERS) {
    const email = `${lower(u.username).replace(/[^a-z0-9]/g, '')}@${EMAIL_DOMAIN}`;
    const nameRef = db.doc(`usernames/${lower(u.username)}`);

    let rec = null;
    try { rec = await auth.getUserByEmail(email); } catch (_) { /* not found */ }
    if (rec) {
      const existing = await db.doc(`users/${rec.uid}`).get();
      if (!existing.exists || existing.data().isDemo !== true) {
        console.log(`SKIP ${u.username}: ${email} belongs to a real account. Nothing was changed.`);
        continue;
      }
    }
    const nameSnap = await nameRef.get();
    if (nameSnap.exists && (!rec || nameSnap.data().uid !== rec.uid)) {
      console.log(`SKIP ${u.username}: that username is taken by another account.`);
      continue;
    }
    if (!rec) {
      rec = await auth.createUser({ email, password: PASSWORD, displayName: u.displayName, emailVerified: true });
    }
    const uid = rec.uid;
    const avatar = await imageFor(`https://picsum.photos/id/${u.avatar}/400/400`, `demo_${lower(u.username)}_avatar`, 'glimpse/avatars');

    await nameRef.set({ uid, username: u.username, createdAt: FieldValue.serverTimestamp() });
    const userRefDoc = db.doc(`users/${uid}`);
    const userExists = (await userRefDoc.get()).exists;
    await userRefDoc.set({
      username: u.username,
      usernameLower: lower(u.username),
      displayName: u.displayName,
      displayNameLower: lower(u.displayName),
      bio: u.bio,
      photoUrl: avatar.url,
      photoPublicId: avatar.publicId || '',
      interests: u.interests,
      onboarded: true,
      isDemo: true,
      settings: {
        pushEnabled: true, notifyOnSave: true, notifyOnFollow: true, defaultPrivate: false,
        searchable: u.searchable !== false,
      },
      // createdAt is only set once, so re-running the seed never changes it.
      ...(userExists ? {} : { createdAt: FieldValue.serverTimestamp() }),
    }, { merge: true });
    await db.doc(`users/${uid}/collections/favorites`).set(
      { name: 'Favorites', itemCount: 0, coverUrl: '', createdAt: FieldValue.serverTimestamp() }, { merge: true });
    await db.doc(`users/${uid}/notifications/welcome`).set({
      type: 'welcome', title: 'Welcome to Glimpse',
      body: 'Discover images, save them to collections and share your own.',
      fromUid: uid, read: false, createdAt: FieldValue.serverTimestamp(),
    });

    const posts = [];
    let n = 0;
    for (const [title, description, category, pic, height, visibility] of u.posts) {
      n += 1;
      const id = `demo_${lower(u.username).replace(/[^a-z0-9]/g, '')}_${n}`;
      const img = await imageFor(`https://picsum.photos/id/${pic}/800/${height}`, id, 'glimpse/seed');
      posts.push({
        id, ownerId: uid, ownerUsername: u.username, title, description, category, visibility,
        imageUrl: img.url, cloudinaryPublicId: img.publicId, width: 800, height,
        createdAt: Timestamp.fromMillis(Date.now() - (USERS.indexOf(u) * 5 + n) * 3600 * 1000),
      });
    }
    created.push({ def: u, uid, posts });
    console.log(`ready: ${u.username} (${email})`);
  }

  // Cross-saves: each demo user saves the first public post of the next demo user into Favorites.
  const saves = new Map(); // postId -> count
  const plan = [];
  created.forEach((c, i) => {
    const other = created[(i + 1) % created.length];
    if (!other || other === c) return;
    const target = other.posts.find((p) => p.visibility === 'public');
    if (!target) return;
    plan.push({ saver: c, target });
    saves.set(target.id, (saves.get(target.id) || 0) + 1);
  });

  for (const c of created) {
    for (const p of c.posts) {
      const existingPost = (await db.doc(`posts/${p.id}`).get()).exists;
      await db.doc(`posts/${p.id}`).set({
        ownerId: p.ownerId, ownerUsername: p.ownerUsername, title: p.title, description: p.description,
        category: p.category, imageUrl: p.imageUrl, cloudinaryPublicId: p.cloudinaryPublicId,
        width: p.width, height: p.height,
        isSample: true, // shown with a small "Sample" badge so demo content is easy to tell apart
        visibility: p.visibility,
        // counters are set only when the post is first created
        ...(existingPost ? {} : { saveCount: p.visibility === 'public' ? (saves.get(p.id) || 0) : 0, viewCount: 0 }),
        searchKeywords: buildSearchKeywords(p.title, p.category, p.ownerUsername),
        createdAt: p.createdAt, updatedAt: FieldValue.serverTimestamp(),
      }, { merge: true });
    }
  }
  for (const { saver, target } of plan) {
    const base = `users/${saver.uid}`;
    await db.doc(`${base}/collections/favorites/items/${target.id}`).set(
      { postId: target.id, category: target.category, savedAt: FieldValue.serverTimestamp() });
    await db.doc(`${base}/saved/${target.id}`).set({
      postId: target.id, category: target.category, ownerId: target.ownerId,
      collectionIds: ['favorites'], counted: true, savedAt: FieldValue.serverTimestamp(),
    });
    await db.doc(`${base}/collections/favorites`).set(
      { itemCount: 1, coverUrl: target.imageUrl }, { merge: true });
    await db.collection(`users/${target.ownerId}/notifications`).doc(`demo_save_${saver.uid}`).set({
      type: 'save', title: 'Your image was saved', body: `@${saver.def.username} saved "${target.title}"`,
      fromUid: saver.uid, postId: target.id, read: false, createdAt: FieldValue.serverTimestamp(),
    });
  }

  // Demo follow graph: each demo user follows the next two demo users (idempotent).
  for (let i = 0; i < created.length; i++) {
    for (const step of [1, 2]) {
      const a = created[i];
      const b = created[(i + step) % created.length];
      if (!b || a.uid === b.uid) continue;
      const followingRef = db.doc(`users/${a.uid}/following/${b.uid}`);
      if ((await followingRef.get()).exists) continue;
      const batch = db.batch();
      batch.set(followingRef, { uid: b.uid, createdAt: FieldValue.serverTimestamp() });
      batch.set(db.doc(`users/${b.uid}/followers/${a.uid}`), { uid: a.uid, createdAt: FieldValue.serverTimestamp() });
      batch.set(db.doc(`users/${b.uid}/notifications/follow_${a.uid}`), {
        type: 'follow', title: 'New follower', body: `@${a.def.username} started following you`,
        fromUid: a.uid, postId: '', read: false, createdAt: FieldValue.serverTimestamp(),
      });
      await batch.commit();
    }
  }

  console.log('\nDone. Demo password:', PASSWORD);
  created.forEach((c) => console.log(`  ${c.def.username.padEnd(14)} ${c.def.username.toLowerCase().replace(/[^a-z0-9]/g, '')}@${EMAIL_DOMAIN}`));
}

(async () => {
  if (!process.env.GOOGLE_APPLICATION_CREDENTIALS && !process.env.FIREBASE_AUTH_EMULATOR_HOST) {
    console.error('Set GOOGLE_APPLICATION_CREDENTIALS to the path of your service-account JSON (kept outside the repo).');
    process.exit(1);
  }
  if (process.argv.includes('--remove')) await removeDemo(); else await seed();
})().catch((e) => { console.error(e); process.exit(1); });
