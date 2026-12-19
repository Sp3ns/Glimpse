// Run from this folder:  npm install && npm test
// Needs the Firebase CLI + Java (the Firestore emulator). It uses the LOCAL emulator only: no cloud project,
// no billing plan. NOTE: these tests were written without being able to run them; run them once and fix
// whatever the emulator reports before relying on the rules.
const { test, before, after, beforeEach } = require('node:test');
const fs = require('node:fs');
const { initializeTestEnvironment, assertFails, assertSucceeds } = require('@firebase/rules-unit-testing');
const {
  doc, getDoc, getDocs, setDoc, updateDoc, deleteDoc, collection, query, where, serverTimestamp, increment, writeBatch,
} = require('firebase/firestore');

let env;
before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-glimpse',
    firestore: { rules: fs.readFileSync('../../firestore.rules', 'utf8') },
  });
});
after(async () => env.cleanup());

const CLOUD = 'e8tsvraj';
const settings = (searchable = true) => ({
  pushEnabled: true, notifyOnSave: true, notifyOnFollow: true, defaultPrivate: false, searchable,
});
const existingUser = (name, searchable = true) => ({
  username: name, usernameLower: name, displayName: name, displayNameLower: name, bio: '', photoUrl: '', photoPublicId: '',
  interests: [], onboarded: true, settings: settings(searchable), createdAt: new Date(),
});
const freshProfile = (name) => ({
  username: name, usernameLower: name.toLowerCase(), displayName: name, displayNameLower: name.toLowerCase(), bio: '',
  photoUrl: '', photoPublicId: '', interests: [], onboarded: false, settings: settings(), createdAt: serverTimestamp(),
});
const newPost = (uid, username, pid = 'abcd1234') => ({
  ownerId: uid, ownerUsername: username, title: 'A nice photo', description: 'hello', category: 'Art', visibility: 'public',
  imageUrl: `https://res.cloudinary.com/${CLOUD}/image/upload/v1700000000/glimpse/posts/${uid}/${pid}.jpg`,
  cloudinaryPublicId: `glimpse/posts/${uid}/${pid}`, width: 800, height: 600, isSample: false, saveCount: 0, viewCount: 0,
  searchKeywords: ['ni', 'nic', 'nice'], createdAt: serverTimestamp(),
});

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'users/alice'), existingUser('alice'));
    await setDoc(doc(db, 'users/bob'), existingUser('bob', false));
    await setDoc(doc(db, 'users/carol'), existingUser('carol'));
    for (const name of ['alice', 'bob', 'carol']) {
      await setDoc(doc(db, `usernames/${name}`), { uid: name, username: name, createdAt: new Date() });
    }
    await setDoc(doc(db, 'users/alice/private/push'), { fcmToken: 'secret' });
    await setDoc(doc(db, 'users/alice/notifications/n1'), { type: 'follow', title: 't', body: 'b', fromUid: 'bob', read: false });
    await setDoc(doc(db, 'posts/pub'), { ...newPost('alice', 'alice'), createdAt: new Date() });
    await setDoc(doc(db, 'posts/priv'), { ...newPost('alice', 'alice', 'privprivp'), visibility: 'private', createdAt: new Date() });
  });
});

const as = (uid) => env.authenticatedContext(uid).firestore();

// ---- visibility -------------------------------------------------------------------------------
test('logged-out users cannot read anything', async () => {
  await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(), 'posts/pub')));
});
test('private posts are readable only by their owner (get and list)', async () => {
  await assertSucceeds(getDoc(doc(as('bob'), 'posts/pub')));
  await assertFails(getDoc(doc(as('bob'), 'posts/priv')));
  await assertSucceeds(getDoc(doc(as('alice'), 'posts/priv')));
  await assertSucceeds(getDocs(query(collection(as('bob'), 'posts'), where('ownerId', '==', 'alice'), where('visibility', '==', 'public'))));
  await assertFails(getDocs(query(collection(as('bob'), 'posts'), where('ownerId', '==', 'alice'))));
});
test('following feed query (whereIn + public) works and never exposes private posts', async () => {
  await assertSucceeds(getDocs(query(collection(as('bob'), 'posts'), where('ownerId', 'in', ['alice']), where('visibility', '==', 'public'))));
  await assertFails(getDocs(query(collection(as('bob'), 'posts'), where('ownerId', 'in', ['alice']))));
});
test('people search only returns profiles with searchable == true', async () => {
  await assertSucceeds(getDocs(query(collection(as('alice'), 'users'), where('settings.searchable', '==', true), where('usernameLower', '>=', 'a'))));
  await assertFails(getDocs(query(collection(as('alice'), 'users'), where('usernameLower', '>=', 'a'))));
});

test('a username can be availability-checked before sign-up, but not listed', async () => {
  const anon = env.unauthenticatedContext().firestore();
  await assertSucceeds(getDoc(doc(anon, 'usernames/alice')));
  await assertFails(getDocs(collection(anon, 'usernames')));
});

// ---- profile creation / username lock ---------------------------------------------------------
async function createProfile(uid, name, ctx = as(uid)) {
  const b = writeBatch(ctx);
  b.set(doc(ctx, `usernames/${name.toLowerCase()}`), { uid, username: name, createdAt: serverTimestamp() });
  b.set(doc(ctx, `users/${uid}`), freshProfile(name));
  b.set(doc(ctx, `users/${uid}/collections/favorites`), { name: 'Favorites', itemCount: 0, coverUrl: '', createdAt: serverTimestamp() });
  b.set(doc(ctx, `users/${uid}/notifications/welcome`), {
    type: 'welcome', title: 'Welcome', body: 'hi', postId: '', fromUid: uid, read: false, createdAt: serverTimestamp(),
  });
  return b.commit();
}
test('a new user can create their profile together with the username reservation', async () => {
  await assertSucceeds(createProfile('dave', 'Dave_1'));
});
test('a taken username cannot be claimed again', async () => {
  await assertSucceeds(createProfile('dave', 'Dave_1'));
  await assertFails(createProfile('erin', 'dave_1'));
});
test('nobody can create a profile for someone else, or add unknown fields', async () => {
  await assertFails(createProfile('dave', 'Dave_1', as('erin')));
  const ctx = as('frank');
  const b = writeBatch(ctx);
  b.set(doc(ctx, 'usernames/frank'), { uid: 'frank', username: 'frank', createdAt: serverTimestamp() });
  b.set(doc(ctx, 'users/frank'), { ...freshProfile('frank'), followersCount: 999 });
  await assertFails(b.commit());
});
test('profile edits: allowed fields only; username and createdAt are fixed', async () => {
  await assertSucceeds(updateDoc(doc(as('alice'), 'users/alice'), { bio: 'hello', displayName: 'Alice', displayNameLower: 'alice' }));
  await assertFails(updateDoc(doc(as('alice'), 'users/alice'), { username: 'hacker' }));
  await assertFails(updateDoc(doc(as('alice'), 'users/alice'), { followersCount: 999 }));
  await assertFails(updateDoc(doc(as('bob'), 'users/alice'), { bio: 'defaced' }));
});
test('the owner can delete their profile and username, nobody else can', async () => {
  await assertFails(deleteDoc(doc(as('bob'), 'users/alice')));
  await assertSucceeds(deleteDoc(doc(as('alice'), 'users/alice')));
});
test('a legacy profile missing fields can still update settings and repair its indexes', async () => {
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    // Shape written by an older app version: no displayNameLower, bio, interests or settings.
    await setDoc(doc(db, 'users/legacy'), { username: 'legacy', displayName: 'Legacy' });
    await setDoc(doc(db, 'usernames/legacy'), { uid: 'legacy', username: 'legacy', createdAt: new Date() });
  });
  const ctx = as('legacy');
  // A settings-only write used to be refused because the untouched fields were missing.
  await assertSucceeds(updateDoc(doc(ctx, 'users/legacy'), { 'settings.searchable': false }));
  // The lowercase IGN index can be restored, but only to the reserved name.
  await assertSucceeds(updateDoc(doc(ctx, 'users/legacy'), { usernameLower: 'legacy' }));
  await assertFails(updateDoc(doc(ctx, 'users/legacy'), { usernameLower: 'alice' }));
  // Unknown settings keys are still rejected.
  await assertFails(updateDoc(doc(ctx, 'users/legacy'), { 'settings.hacked': true }));
});

// ---- IGN changes ------------------------------------------------------------------------------
async function changeUsername(uid, from, to) {
  const ctx = as(uid);
  const b = writeBatch(ctx);
  b.delete(doc(ctx, `usernames/${from.toLowerCase()}`));
  b.set(doc(ctx, `usernames/${to.toLowerCase()}`), { uid, username: to, createdAt: serverTimestamp() });
  b.update(doc(ctx, `users/${uid}`), { username: to, usernameLower: to.toLowerCase(), usernameChangedAt: serverTimestamp() });
  return b.commit();
}
test('IGN change: reservation swap, uniqueness and the 14-day cooldown', async () => {
  // Renaming the profile without releasing the old reservation is refused.
  await assertFails(updateDoc(doc(as('alice'), 'users/alice'), {
    username: 'alice_x', usernameLower: 'alice_x', usernameChangedAt: serverTimestamp(),
  }));
  // The change timestamp is mandatory.
  await assertFails(updateDoc(doc(as('alice'), 'users/alice'), { username: 'alice_x', usernameLower: 'alice_x' }));
  // Another user's name cannot be claimed.
  await assertFails(changeUsername('carol', 'carol', 'bob'));
  // A valid swap works.
  await assertSucceeds(changeUsername('alice', 'alice', 'alice_2'));
  // A second change during the cooldown is refused.
  await assertFails(changeUsername('alice', 'alice_2', 'alice_3'));
});

// ---- follow graph -----------------------------------------------------------------------------
async function follow(me, target, { notif = true } = {}) {
  const ctx = as(me);
  const b = writeBatch(ctx);
  b.set(doc(ctx, `users/${me}/following/${target}`), { uid: target, createdAt: serverTimestamp() });
  b.set(doc(ctx, `users/${target}/followers/${me}`), { uid: me, createdAt: serverTimestamp() });
  if (notif) {
    b.set(doc(ctx, `users/${target}/notifications/follow_${me}`), {
      type: 'follow', title: 'New follower', body: `@${me} started following you`, postId: '', fromUid: me, read: false,
      createdAt: serverTimestamp(),
    });
  }
  return b.commit();
}
test('following writes the mirrored pair and a follow notification', async () => {
  await assertSucceeds(follow('bob', 'alice'));
});
test('a one-sided follow, a self-follow and a forged follower are all refused', async () => {
  await assertFails(setDoc(doc(as('bob'), 'users/bob/following/alice'), { uid: 'alice', createdAt: serverTimestamp() }));
  await assertFails(setDoc(doc(as('bob'), 'users/alice/followers/bob'), { uid: 'bob', createdAt: serverTimestamp() }));
  await assertFails(follow('alice', 'alice'));
  const ctx = as('bob'); // bob pretends carol follows alice
  const b = writeBatch(ctx);
  b.set(doc(ctx, 'users/carol/following/alice'), { uid: 'alice', createdAt: serverTimestamp() });
  b.set(doc(ctx, 'users/alice/followers/carol'), { uid: 'carol', createdAt: serverTimestamp() });
  await assertFails(b.commit());
});
test('a follow notification needs the follow itself in the same write', async () => {
  await assertFails(setDoc(doc(as('bob'), 'users/alice/notifications/follow_bob'), {
    type: 'follow', title: 'New follower', body: 'x', postId: '', fromUid: 'bob', read: false, createdAt: serverTimestamp(),
  }));
});
test('unfollow: the follower removes both sides and their notification', async () => {
  await assertSucceeds(follow('bob', 'alice'));
  const ctx = as('bob');
  const b = writeBatch(ctx);
  b.delete(doc(ctx, 'users/bob/following/alice'));
  b.delete(doc(ctx, 'users/alice/followers/bob'));
  b.delete(doc(ctx, 'users/alice/notifications/follow_bob'));
  await assertSucceeds(b.commit());
});
test('a third party cannot remove someone else\'s follow, but the followed user can remove a follower', async () => {
  await assertSucceeds(follow('bob', 'alice'));
  await assertFails(deleteDoc(doc(as('carol'), 'users/alice/followers/bob')));
  await assertSucceeds(deleteDoc(doc(as('alice'), 'users/alice/followers/bob')));
  await assertSucceeds(deleteDoc(doc(as('alice'), 'users/bob/following/alice')));
});
test('follower lists are readable by signed-in users only', async () => {
  await assertSucceeds(follow('bob', 'alice'));
  await assertSucceeds(getDocs(collection(as('carol'), 'users/alice/followers')));
  await assertFails(getDocs(collection(env.unauthenticatedContext().firestore(), 'users/alice/followers')));
});

// ---- blocking ---------------------------------------------------------------------------------
async function block(me, target) {
  const ctx = as(me);
  const b = writeBatch(ctx);
  b.set(doc(ctx, `users/${me}/blocked/${target}`), { uid: target, createdAt: serverTimestamp() });
  b.set(doc(ctx, `users/${target}/blockedBy/${me}`), { blocker: me, createdAt: serverTimestamp() });
  return b.commit();
}
test('blocking writes the mirrored pair, hides both sides and stops follows', async () => {
  await assertSucceeds(block('bob', 'alice'));
  // One-sided block is refused.
  await assertFails(setDoc(doc(as('carol'), 'users/carol/blocked/alice'), { uid: 'alice', createdAt: serverTimestamp() }));
  // Neither side can follow the other any more.
  await assertFails(follow('bob', 'alice'));
  await assertFails(follow('alice', 'bob'));
  // Profiles and posts of the blocked account cannot be opened.
  await assertFails(getDoc(doc(as('bob'), 'users/alice')));
  await assertFails(getDoc(doc(as('alice'), 'users/bob')));
  await assertFails(getDoc(doc(as('bob'), 'posts/pub')));
  // Only the blocker can undo the block.
  await assertFails(deleteDoc(doc(as('alice'), 'users/alice/blockedBy/bob')));
  const ctx = as('bob');
  const b = writeBatch(ctx);
  b.delete(doc(ctx, 'users/bob/blocked/alice'));
  b.delete(doc(ctx, 'users/alice/blockedBy/bob'));
  await assertSucceeds(b.commit());
});

// ---- reports ----------------------------------------------------------------------------------
test('reports are write-only and can only be filed by the reporter', async () => {
  await assertSucceeds(setDoc(doc(as('bob'), 'reports/post_pub_bob'), {
    type: 'post', targetId: 'pub', targetOwnerId: 'alice', reporterId: 'bob', reason: 'spam', details: '',
    status: 'open', createdAt: serverTimestamp(),
  }));
  await assertFails(getDoc(doc(as('bob'), 'reports/post_pub_bob')));
  await assertFails(setDoc(doc(as('bob'), 'reports/user_alice_carol'), {
    type: 'user', targetId: 'alice', targetOwnerId: 'alice', reporterId: 'carol', reason: 'spam', details: '',
    status: 'open', createdAt: serverTimestamp(),
  }));
  await assertFails(setDoc(doc(as('bob'), 'reports/post_pub_bob2'), {
    type: 'post', targetId: 'pub', targetOwnerId: 'alice', reporterId: 'bob', reason: 'not-a-reason', details: '',
    status: 'open', createdAt: serverTimestamp(),
  }));
});

// ---- saves and counters -----------------------------------------------------------------------
const savedDoc = (ctx, uid, postId, counted) => ({ postId, category: 'Art', ownerId: 'alice', collectionIds: ['favorites'], counted, savedAt: serverTimestamp() });
test('saving a public post: saved doc + saveCount +1 + notification in one write', async () => {
  const ctx = as('bob');
  const b = writeBatch(ctx);
  b.set(doc(ctx, 'users/bob/saved/pub'), savedDoc(ctx, 'bob', 'pub', true));
  b.update(doc(ctx, 'posts/pub'), { saveCount: increment(1) });
  b.set(doc(ctx, 'users/alice/notifications/save_bob_pub'), {
    type: 'save', title: 'Your image was saved', body: '@bob saved "x"', postId: 'pub', fromUid: 'bob', read: false, createdAt: serverTimestamp(),
  });
  await assertSucceeds(b.commit());
});
test('saveCount cannot be changed on its own, by more than one, or without a counted save', async () => {
  await assertFails(updateDoc(doc(as('bob'), 'posts/pub'), { saveCount: increment(1) }));
  const ctx = as('bob');
  const b = writeBatch(ctx);
  b.set(doc(ctx, 'users/bob/saved/pub'), savedDoc(ctx, 'bob', 'pub', true));
  b.update(doc(ctx, 'posts/pub'), { saveCount: increment(5) });
  await assertFails(b.commit());
  const c = writeBatch(ctx);
  c.set(doc(ctx, 'users/bob/saved/pub'), savedDoc(ctx, 'bob', 'pub', false)); // claims "not counted" but still bumps
  c.update(doc(ctx, 'posts/pub'), { saveCount: increment(1) });
  await assertFails(c.commit());
});
test('the owner saving their own post is recorded as not counted', async () => {
  await assertFails(setDoc(doc(as('alice'), 'users/alice/saved/pub'), savedDoc(null, 'alice', 'pub', true)));
  await assertSucceeds(setDoc(doc(as('alice'), 'users/alice/saved/pub'), savedDoc(null, 'alice', 'pub', false)));
});
test('private posts of others cannot be saved', async () => {
  await assertFails(setDoc(doc(as('bob'), 'users/bob/saved/priv'), savedDoc(null, 'bob', 'priv', false)));
});
test('un-saving reverses the count only together with deleting the saved doc', async () => {
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'users/bob/saved/pub'), savedDoc(null, 'bob', 'pub', true));
    await updateDoc(doc(db, 'posts/pub'), { saveCount: 1 });
  });
  await assertFails(updateDoc(doc(as('bob'), 'posts/pub'), { saveCount: increment(-1) }));
  const ctx = as('bob');
  const b = writeBatch(ctx);
  b.delete(doc(ctx, 'users/bob/saved/pub'));
  b.update(doc(ctx, 'posts/pub'), { saveCount: increment(-1) });
  await assertSucceeds(b.commit());
});

// ---- views ------------------------------------------------------------------------------------
test('a viewer counts once: view doc + viewCount +1; repeating or bumping alone fails', async () => {
  const ctx = as('bob');
  const b = writeBatch(ctx);
  b.set(doc(ctx, 'posts/pub/views/bob'), { at: serverTimestamp() });
  b.update(doc(ctx, 'posts/pub'), { viewCount: increment(1) });
  await assertSucceeds(b.commit());
  const again = writeBatch(ctx);
  again.set(doc(ctx, 'posts/pub/views/bob'), { at: serverTimestamp() });
  again.update(doc(ctx, 'posts/pub'), { viewCount: increment(1) });
  await assertFails(again.commit());
  await assertFails(updateDoc(doc(as('carol'), 'posts/pub'), { viewCount: increment(1) }));
});
test('owners cannot count views on their own post, and private posts get no views', async () => {
  const ctx = as('alice');
  const b = writeBatch(ctx);
  b.set(doc(ctx, 'posts/pub/views/alice'), { at: serverTimestamp() });
  b.update(doc(ctx, 'posts/pub'), { viewCount: increment(1) });
  await assertFails(b.commit());
  await assertFails(setDoc(doc(as('bob'), 'posts/priv/views/bob'), { at: serverTimestamp() }));
});

// ---- notifications ----------------------------------------------------------------------------
test('notifications are private to their owner and cannot be forged', async () => {
  await assertFails(getDoc(doc(as('bob'), 'users/alice/notifications/n1')));
  await assertSucceeds(getDoc(doc(as('alice'), 'users/alice/notifications/n1')));
  await assertFails(setDoc(doc(as('bob'), 'users/alice/notifications/fake'), {
    type: 'save', title: 'x', body: 'y', postId: 'pub', fromUid: 'bob', read: false, createdAt: serverTimestamp(),
  }));
  await assertFails(setDoc(doc(as('bob'), 'users/alice/notifications/fake2'), {
    type: 'follow', title: 'x', body: 'y', postId: '', fromUid: 'carol', read: false, createdAt: serverTimestamp(),
  }));
  await assertSucceeds(updateDoc(doc(as('alice'), 'users/alice/notifications/n1'), { read: true }));
  await assertFails(updateDoc(doc(as('alice'), 'users/alice/notifications/n1'), { title: 'changed' }));
});
test('private account data (push token) is owner-only', async () => {
  await assertFails(getDoc(doc(as('bob'), 'users/alice/private/push')));
  await assertSucceeds(getDoc(doc(as('alice'), 'users/alice/private/push')));
});

// ---- posts ------------------------------------------------------------------------------------
test('creating posts: own account, Cloudinary image, zero counters only', async () => {
  await assertSucceeds(setDoc(doc(as('alice'), 'posts/ok'), newPost('alice', 'alice', 'okokokok')));
  await assertFails(setDoc(doc(as('bob'), 'posts/steal'), newPost('alice', 'alice', 'stealstl')));
  await assertFails(setDoc(doc(as('alice'), 'posts/hot'), { ...newPost('alice', 'alice', 'hothothot'), saveCount: 500 }));
  await assertFails(setDoc(doc(as('alice'), 'posts/bad'), { ...newPost('alice', 'alice', 'badbadbad'), imageUrl: 'https://evil.example/x.jpg' }));
});
test('editing posts: owner content fields only', async () => {
  await assertSucceeds(updateDoc(doc(as('alice'), 'posts/pub'), { title: 'New title' }));
  await assertFails(updateDoc(doc(as('alice'), 'posts/pub'), { saveCount: 99 }));
  await assertFails(updateDoc(doc(as('bob'), 'posts/pub'), { title: 'Defaced' }));
  await assertFails(deleteDoc(doc(as('bob'), 'posts/pub')));
  await assertSucceeds(deleteDoc(doc(as('alice'), 'posts/pub')));
});

// ---- collections ------------------------------------------------------------------------------
test('collections are private to their owner', async () => {
  await assertSucceeds(setDoc(doc(as('alice'), 'users/alice/collections/c1'), { name: 'Trips', itemCount: 0, coverUrl: '', createdAt: serverTimestamp() }));
  await assertFails(getDoc(doc(as('bob'), 'users/alice/collections/c1')));
});
