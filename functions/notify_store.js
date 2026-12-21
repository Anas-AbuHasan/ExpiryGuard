const { createHash } = require('node:crypto');
const { FieldValue } = require('firebase-admin/firestore');
const { logger } = require('firebase-functions');

function newProductHandler(db, messaging) {
  return async (event) => {
    const batch = event.data?.data();
    if (!batch || typeof batch.storeId !== 'string' ||
        !batch.storeId || batch.storeId.includes('/') ||
        typeof batch.productName !== 'string') return;

    const ownerRef = db.collection('users').doc(batch.storeId);
    const owner = (await ownerRef.get()).data();
    if (owner?.role !== 'store' || owner.isActive !== true ||
        !Array.isArray(owner.fcmTokens)) return;

    const tokens = [...new Set(owner.fcmTokens.filter(
      (token) => typeof token === 'string' && token.length > 0,
    ))];
    if (tokens.length === 0) return;

    const batchId = event.params.batchId;
    // Firestore can deliver one creation event to multiple invocations.
    // A durable claim commits before sending, so an uncertain send is not
    // repeated after a crash or a duplicate delivery.
    const eventKey = createHash('sha256').update(event.id).digest('hex');
    const claim = db.collection('productNotificationClaims').doc(eventKey);
    try {
      await claim.create({ batchId, storeId: batch.storeId, claimedAt: FieldValue.serverTimestamp() });
    } catch (error) {
      if (error.code === 6) return; // Firestore ALREADY_EXISTS
      throw error;
    }

    const invalidTokens = [];
    const notification = {
      title: 'منتج جديد من المورد',
      body: batch.productName.slice(0, 150),
    };
    const collapseId = createHash('sha256').update(batchId).digest('hex');

    for (let offset = 0; offset < tokens.length; offset += 500) {
      const group = tokens.slice(offset, offset + 500);
      const result = await messaging.sendEachForMulticast({
        tokens: group,
        notification,
        data: { batchId },
        android: { notification: { tag: batchId } },
        apns: { headers: { 'apns-collapse-id': collapseId } },
        webpush: { notification: { tag: batchId } },
      });
      result.responses.forEach(({ error }, index) => {
        if (!error) return;
        if (error.code === 'messaging/registration-token-not-registered' ||
            error.code === 'messaging/invalid-registration-token') {
          invalidTokens.push(group[index]);
        } else {
          logger.error('Store notification failed', { batchId, code: error.code });
        }
      });
    }
    if (invalidTokens.length) {
      await ownerRef.update({ fcmTokens: FieldValue.arrayRemove(...invalidTokens) });
    }
  };
}

module.exports = { newProductHandler };
