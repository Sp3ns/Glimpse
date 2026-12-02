// Run from this folder:  npm install && npm test   (needs the Firebase CLI; uses the local Firestore emulator only)
const { test, before, after, beforeEach } = require('node:test');
const fs = require('node:fs');
const { initializeTestEnvironment, assertFails, assertSucceeds } = require('@firebase/rules-unit-testing');
const { doc, getDoc, getDocs, setDoc, updateDoc, collection, query, where, increment } = require('firebase/firestore');

let env;
before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-glimpse',
    firestore: { rules: fs.readFileSync('../../firestore.rules', 'utf8') },
  });
});
after(async () => env.cleanup());
beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'users/alice'), { username: 'alice', usernameLower: 'alice', displayName: 'Alice', displayNameLower: 'alice', bio: '', photoUrl: '', interests: [], onboarded: true, settings: { searchable: true } });
    await setDoc(doc(db, 'users/bob'), { username: 'bob', usernameLower: 'bob', displayName: 'Bob', displayNameLower: 'bob', bio: '', photoUrl: '', interests: [], onboarded: true, settings: { searchable: false } });
    await setDoc(doc(db, 'users/alice/private/push'), { fcmToken: 'secret' });
    await setDoc(doc(db, 'posts/pub'), { ownerId: 'alice', ownerUsername: 'alice', visibility: 'public', saveCount: 1, viewCount: 0, title: 'Public one', description: '', category: 'Art', searchKeywords: [] });
    await setDoc(doc(db, 'posts/priv'), { ownerId: 'alice', ownerUsername: 'alice', visibility: 'private', saveCount: 1, viewCount: 0, title: 'Private one', description: '', category: 'Art', searchKeywords: [] });
  });
});

const as = (uid) => env.authenticatedContext(uid).firestore();

test('logged-out users cannot read anything', async () => {
  await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(), 'posts/pub')));
});
test('other users can read public posts but not private ones', async () => {
  await assertSucceeds(getDoc(doc(as('bob'), 'posts/pub')));
  await assertFails(getDoc(doc(as('bob'), 'posts/priv')));
  await assertSucceeds(getDoc(doc(as('alice'), 'posts/priv')));
});
test('listing alice posts as bob only works when restricted to public', async () => {
  await assertSucceeds(getDocs(query(collection(as('bob'), 'posts'), where('ownerId', '==', 'alice'), where('visibility', '==', 'public'))));
  await assertFails(getDocs(query(collection(as('bob'), 'posts'), where('ownerId', '==', 'alice'))));
});
test('people search only returns profiles with searchable == true', async () => {
  await assertSucceeds(getDocs(query(collection(as('alice'), 'users'), where('settings.searchable', '==', true), where('usernameLower', '>=', 'a'))));
  await assertFails(getDocs(query(collection(as('alice'), 'users'), where('usernameLower', '>=', 'a'))));
});
test('push token is private to its owner', async () => {
  await assertFails(getDoc(doc(as('bob'), 'users/alice/private/push')));
  await assertSucceeds(getDoc(doc(as('alice'), 'users/alice/private/push')));
});
test('users cannot edit other profiles or posts', async () => {
  await assertFails(updateDoc(doc(as('bob'), 'users/alice'), { bio: 'hacked' }));
  await assertFails(updateDoc(doc(as('bob'), 'posts/pub'), { title: 'Hacked title' }));
});
test('save counter: +1 on public, never +2, -1 allowed even after post turns private', async () => {
  await assertSucceeds(updateDoc(doc(as('bob'), 'posts/pub'), { saveCount: increment(1) }));
  await assertFails(updateDoc(doc(as('bob'), 'posts/pub'), { saveCount: increment(2) }));
  await assertFails(updateDoc(doc(as('bob'), 'posts/priv'), { saveCount: increment(1) }));
  await assertSucceeds(updateDoc(doc(as('bob'), 'posts/priv'), { saveCount: increment(-1) }));
});
