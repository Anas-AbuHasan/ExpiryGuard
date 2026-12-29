importScripts('https://www.gstatic.com/firebasejs/11.6.0/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/11.6.0/firebase-messaging-compat.js');

firebase.initializeApp({
  apiKey: 'AIzaSyDrJKuAah3xnc9hUuCLJsilhm_g96fwouE',
  appId: '1:675704381474:web:fbc494c345ec52ca8c6a7b',
  messagingSenderId: '675704381474',
  projectId: 'expg-4036e',
  storageBucket: 'expg-4036e.firebasestorage.app',
});

firebase.messaging();
