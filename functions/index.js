const { initializeApp } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');
const { getMessaging } = require('firebase-admin/messaging');
const { onDocumentCreated } = require('firebase-functions/v2/firestore');
const { newProductHandler } = require('./notify_store');

initializeApp();

exports.notifyStoreOfNewProduct = onDocumentCreated(
  'productBatches/{batchId}',
  newProductHandler(getFirestore(), getMessaging()),
);
