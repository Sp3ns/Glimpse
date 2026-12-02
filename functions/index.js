// Server-side operations. Secrets are stored with `firebase functions:secrets:set`,
// never in the Flutter app.
const { onDocumentDeleted, onDocumentCreated } = require('firebase-functions/v2/firestore');
const { defineSecret } = require('firebase-functions/params');
const admin = require('firebase-admin');
const cloudinary = require('cloudinary').v2;

admin.initializeApp();

const CLOUD_NAME = defineSecret('CLOUDINARY_CLOUD_NAME');
const API_KEY = defineSecret('CLOUDINARY_API_KEY');
const API_SECRET = defineSecret('CLOUDINARY_API_SECRET');

// When a post is deleted (Firestore rules guarantee only its owner can), remove the image from Cloudinary.
// Other users' saved references are NOT touched; the app shows them as "no longer available".
exports.cleanupCloudinaryAsset = onDocumentDeleted(
  { document: 'posts/{postId}', secrets: [CLOUD_NAME, API_KEY, API_SECRET] },
  async (event) => {
    const data = event.data && event.data.data();
    if (!data || data.isSample || !data.cloudinaryPublicId) return;
    cloudinary.config({
      cloud_name: CLOUD_NAME.value(),
      api_key: API_KEY.value(),
      api_secret: API_SECRET.value(),
      secure: true,
    });
    await cloudinary.uploader.destroy(data.cloudinaryPublicId, { invalidate: true });
  }
);

// Push notification for every new in-app notification, respecting the user's preferences.
exports.pushOnNotification = onDocumentCreated('users/{uid}/notifications/{nid}', async (event) => {
  const n = event.data && event.data.data();
  if (!n || n.type === 'welcome') return;
  const userRef = admin.firestore().doc(`users/${event.params.uid}`);
  const pushRef = userRef.collection('private').doc('push');
  const user = (await userRef.get()).data();
  const push = (await pushRef.get()).data();
  if (!user || !push || !push.fcmToken) return;
  const s = user.settings || {};
  if (s.pushEnabled === false) return;
  if (n.type === 'save' && s.notifyOnSave === false) return;
  try {
    await admin.messaging().send({
      token: push.fcmToken,
      notification: { title: n.title, body: n.body },
      data: { type: String(n.type || ''), postId: String(n.postId || '') },
    });
  } catch (e) {
    if (e.code === 'messaging/registration-token-not-registered') {
      await pushRef.delete();
    }
  }
});
