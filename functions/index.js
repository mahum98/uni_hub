/**
 * Import function triggers from their respective submodules:
 *
 * const {onCall} = require("firebase-functions/v2/https");
 * const {onDocumentWritten} = require("firebase-functions/v2/firestore");
 *
 * See a full list of supported triggers at https://firebase.google.com/docs/functions
 */

const {onRequest} = require("firebase-functions/v2/https");
const logger = require("firebase-functions/logger");

// Create and deploy your first functions
// https://firebase.google.com/docs/functions/get-started

// exports.helloWorld = onRequest((request, response) => {
//   logger.info("Hello logs!", {structuredData: true});
//   response.send("Hello from Firebase!");
// });
const functions = require('firebase-functions');
const admin = require('firebase-admin');
admin.initializeApp();

exports.updateEventStatus = functions.pubsub.schedule('every 1 hours').onRun(async (context) => {
  const now = new Date();
  const eventsRef = admin.firestore().collection('events');

  const snapshot = await eventsRef.get();
  for (const doc of snapshot.docs) {
    const event = doc.data();
    const eventDate = event.eventDate.toDate();
    const endTime = event.endTime ? event.endTime.toDate() : null;

    if (event.isAllDay && now > eventDate) {
      await doc.ref.update({ happened: true });
      console.log(`Marked all-day event ${doc.id} as happened`);
    } else if (endTime && now > endTime) {
      await doc.ref.update({ happened: true });
      console.log(`Marked time-based event ${doc.id} as happened`);
    }
  }
  return null;
});