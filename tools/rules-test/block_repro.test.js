// Regression tests for the app's block flow (mirrored pair + best-effort clean-up),
// run against the local Firestore emulator with the project's rules.
const { test, before, after } = require('node:test');
const fs = require('node:fs');
const { initializeTestEnvironment, assertSucceeds, assertFails } = require('@firebase/rules-unit-testing');
const {
  doc, setDoc, runTransaction, serverTimestamp, writeBatch,
} = require('firebase/firestore');

let env;
before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-glimpse',
    firestore: { rules: fs.readFileSync('../../firestore.rules', 'utf8') },
  });
});
after(async () => env.cleanup());

const settings = { pushEnabled: true, notifyOnSave: true, notifyOnFollow: true, defaultPrivate: false, searchable: true };
const user = (name) => ({
  username: name, usernameLower: name, displayName: name, displayNameLower: name, bio: '', photoUrl: '', photoPublicId: '',
  interests: [], onboarded: true, settings, createdAt: new Date(),
});

async function seed() {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'users/alice'), user('alice'));
    await setDoc(doc(db, 'users/bob'), user('bob'));
    // bob follows alice (mirrored pair + notification in alice's inbox)
    await setDoc(doc(db, 'users/bob/following/alice'), { uid: 'alice', createdAt: new Date() });
    await setDoc(doc(db, 'users/alice/followers/bob'), { uid: 'bob', createdAt: new Date() });
    await setDoc(doc(db, 'users/alice/notifications/follow_bob'), {
      type: 'follow', title: 'New follower', body: '@bob follows you', postId: '', fromUid: 'bob', read: false, createdAt: new Date(),
    });
  });
}

// The core of ModerationRepository.block(): only the mirrored pair is transactional.
async function writePair(me, target) {
  const db = env.authenticatedContext(me).firestore();
  const blockRef = doc(db, `users/${me}/blocked/${target}`);
  const blockedByRef = doc(db, `users/${target}/blockedBy/${me}`);
  return runTransaction(db, async (tx) => {
    const existing = await tx.get(blockRef);
    if (existing.exists()) return;
    tx.set(blockRef, { uid: target, createdAt: serverTimestamp() });
    tx.set(blockedByRef, { blocker: me, createdAt: serverTimestamp() });
  });
}

async function cleanup(me, target) {
  const db = env.authenticatedContext(me).firestore();
  const b = writeBatch(db);
  b.delete(doc(db, `users/${me}/following/${target}`));
  b.delete(doc(db, `users/${target}/followers/${me}`));
  b.delete(doc(db, `users/${target}/notifications/follow_${me}`));
  return b.commit();
}

test('block pair succeeds and follow clean-up succeeds for normal data', async () => {
  await seed();
  await assertSucceeds(writePair('bob', 'alice'));
  await assertSucceeds(cleanup('bob', 'alice'));
  // The mirrored block hides both sides.
  const db = env.authenticatedContext('bob').firestore();
  await assertFails(require('firebase/firestore').getDoc(doc(db, 'users/alice')));
});

test('block pair succeeds even when the mirror already exists (alice blocked bob first)', async () => {
  await seed();
  await assertSucceeds(writePair('alice', 'bob')); // alice blocks bob first
  await assertSucceeds(writePair('bob', 'alice')); // bob blocks alice back: blockedBy/bob now updated
});

test('a legacy follow notification without fromUid only fails the clean-up batch, never the block', async () => {
  await seed();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    // Old data: notification without fromUid.
    await setDoc(doc(db, 'users/alice/notifications/follow_bob'), { type: 'follow', title: 'x', read: false });
  });
  await assertSucceeds(writePair('bob', 'alice')); // the block itself always lands
  await assertFails(cleanup('bob', 'alice')); // the clean-up may be refused, and that is tolerated
});
