// This service worker is intentionally configured at deployment time.
// Firebase client settings are public identifiers; server credentials must never appear here.
importScripts('https://www.gstatic.com/firebasejs/10.14.1/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/10.14.1/firebase-messaging-compat.js');

// Replace via the private config.js deployment step.
self.addEventListener('push', () => {
  // Firebase Messaging attaches its own listener after initializeApp is added.
});

