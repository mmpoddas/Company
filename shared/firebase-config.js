/**
 * MS Development OS — Public Firebase Client Configuration (Spark Free Plan)
 * Note: Firebase Web App config values are PUBLIC client identifiers (NOT secrets).
 * Real data protection is enforced by Firebase Auth (Google Sign-In) + firestore.rules.
 * Gemini/Groq/OpenRouter API keys and GitHub tokens stay strictly in browser localStorage.
 */
(function (global) {
  'use strict';

  global.MSDEV_FIREBASE_CONFIG = {
    apiKey: 'AIzaSyBYsfpS8eqYZx9LnMVymVvPuE86gsQSOdY',
    authDomain: 'ms-dev-os-2026.firebaseapp.com',
    projectId: 'ms-dev-os-2026',
    storageBucket: 'ms-dev-os-2026.firebasestorage.app',
    messagingSenderId: '32421828996',
    appId: '1:32421828996:web:40974958fe38a2cd3e65d1',
    measurementId: 'G-290J8969EJ'
  };

  global.MSDEV_OWNER_EMAIL = 'mithishadilhara2007@gmail.com';
  global.MSDEV_FIREBASE_SDK_VERSION = '11.6.1';
})(window);
