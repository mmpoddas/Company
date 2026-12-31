/**
 * MS Development OS — Firebase Auth (Real Owner Login) & Cloud Firestore Sync
 * Uses Firebase JS SDK v11.6.1 modular CDN (Rs. 0 Spark Free Plan, no build step).
 * Syncs company OS state across Phone <-> PC strictly under /owners/{uid}/...
 * SECURITY: Gemini/Groq/OpenRouter API keys and GitHub tokens NEVER leave localStorage.
 */
(function (global) {
  'use strict';

  const cfg = global.MSDEV_FIREBASE_CONFIG;
  const OWNER_EMAIL = String(global.MSDEV_OWNER_EMAIL || 'mithishadilhara2007@gmail.com').toLowerCase();
  const SDK_VER = global.MSDEV_FIREBASE_SDK_VERSION || '11.6.1';
  const BASE_CDN = `https://www.gstatic.com/firebasejs/${SDK_VER}`;

  let sdk = null;
  let app = null;
  let auth = null;
  let db = null;
  let initPromise = null;
  let unsubCore = null;
  let unsubMeetings = null;
  let unsubDeliverables = null;
  let unsubStore = null;
  let pushTimer = null;
  let applyingRemote = false;

  // In-memory mirrors of the 3 Firestore paths
  let remoteCore = null;
  let remoteMeetings = new Map();
  let remoteDeliverables = new Map();
  let lastPushedMeetingsSig = new Map();
  let lastPushedDelivsSig = new Map();
  let initialSyncDone = false;

  const state = {
    configured: Boolean(cfg && cfg.projectId && cfg.apiKey),
    ready: false,
    user: null,
    authorized: false,
    status: 'signed_out', // signed_out | signing_in | syncing | synced | offline | denied | error
    lastSyncedAt: null,
    error: ''
  };

  const listeners = new Set();
  function emit() {
    const snap = getState();
    listeners.forEach(fn => {
      try { fn(snap); } catch {}
    });
  }

  function getState() {
    return {
      configured: state.configured,
      ready: state.ready,
      user: state.user ? {
        uid: state.user.uid,
        email: state.user.email || '',
        displayName: state.user.displayName || 'Owner',
        photoURL: state.user.photoURL || ''
      } : null,
      authorized: state.authorized,
      status: state.status,
      lastSyncedAt: state.lastSyncedAt,
      error: state.error,
      projectId: cfg?.projectId || '',
      ownerEmail: OWNER_EMAIL
    };
  }

  function subscribe(fn) {
    listeners.add(fn);
    try { fn(getState()); } catch {}
    return () => listeners.delete(fn);
  }

  function logFirestoreError(operationType, path, err) {
    const info = {
      error: err?.message || String(err),
      code: err?.code || '',
      operationType,
      path,
      authInfo: {
        userId: auth?.currentUser?.uid || null,
        email: auth?.currentUser?.email || null,
        emailVerified: Boolean(auth?.currentUser?.emailVerified)
      }
    };
    console.warn('[MSDevCloud]', JSON.stringify(info));
    return info;
  }

  function friendlyAuthError(err) {
    const code = err?.code || '';
    if (code === 'auth/unauthorized-domain') {
      return `Domain "${location.hostname}" authorize කරලා නැහැ! Firebase Console → Authentication → Settings → Authorized domains ගිහින් "${location.hostname}" add කරන්න.`;
    }
    if (code === 'auth/operation-not-allowed') {
      return 'Firebase Console → Authentication → Sign-in method → Google enable කරලා Save කරන්න.';
    }
    if (code === 'auth/popup-closed-by-user') {
      return 'Google Sign-In popup එක close වුණා. නැවත try කරන්න.';
    }
    if (code === 'auth/network-request-failed') {
      return 'Internet connection check කරලා නැවත try කරන්න.';
    }
    return err?.message || 'Sign-in error.';
  }

  function friendlyFirestoreError(err) {
    const code = err?.code || '';
    if (code === 'permission-denied') {
      return 'Permission denied! Owner Gmail එකෙන් login වෙලාද සහ firestore.rules publish කරලාද check කරන්න.';
    }
    if (code === 'unavailable') {
      return 'Offline — local changes browser එකේ safe. Internet ආවම auto-sync වෙයි.';
    }
    return err?.message || 'Cloud sync error.';
  }

  function stripSensitive(obj) {
    if (Array.isArray(obj)) return obj.map(stripSensitive);
    if (obj && typeof obj === 'object') {
      const out = {};
      for (const [k, v] of Object.entries(obj)) {
        if (/^(apiKey|ghToken|githubToken|accessToken|password|secret)$/i.test(k)) continue;
        if (v !== undefined) out[k] = stripSensitive(v);
      }
      return out;
    }
    return obj;
  }

  function buildCorePayload(localState) {
    const company = stripSensitive({ ...(localState.company || {}) });
    return {
      version: Number(localState.version || 1),
      updatedAt: localState.updatedAt || new Date().toISOString(),
      updatedBy: state.user?.email || OWNER_EMAIL,
      ownerEmail: OWNER_EMAIL,
      company,
      bots: stripSensitive((localState.bots || []).slice(0, 30)),
      memory: stripSensitive((localState.memory || []).slice(-500)),
      activeMeeting: stripSensitive(localState.activeMeeting || { id: 'MTG-002', number: 2, topic: 'Weekly Team Room', transcript: [] }),
      tasks: stripSensitive((localState.tasks || []).slice(-500)),
      activity: stripSensitive((localState.activity || []).slice(0, 150))
    };
  }

  function buildMeetingPayload(m, updatedAt) {
    return {
      id: String(m.id || ''),
      number: Number(m.number || 0),
      date: String(m.date || '').slice(0, 40),
      topic: String(m.topic || 'Meeting').slice(0, 300),
      status: ['ended', 'active', 'archived'].includes(m.status) ? m.status : 'ended',
      summary: String(m.summary || '').slice(0, 10000),
      decisions: Array.isArray(m.decisions) ? m.decisions.slice(0, 100).map(d => String(d)) : [],
      createdTaskIds: Array.isArray(m.createdTaskIds) ? m.createdTaskIds.slice(0, 100).map(x => String(x)) : [],
      transcript: Array.isArray(m.transcript) ? stripSensitive(m.transcript.slice(-500)) : [],
      updatedAt: String(updatedAt || new Date().toISOString()).slice(0, 64)
    };
  }

  function buildDeliverablePayload(d, updatedAt) {
    return {
      id: String(d.id || ''),
      taskId: String(d.taskId || '').slice(0, 80),
      botId: String(d.botId || 'pm').slice(0, 40),
      title: String(d.title || 'Deliverable').slice(0, 300),
      type: String(d.type || 'plan').slice(0, 40),
      content: String(d.content || '').slice(0, 900000),
      createdAt: String(d.createdAt || '').slice(0, 64),
      approved: Boolean(d.approved),
      updatedAt: String(updatedAt || new Date().toISOString()).slice(0, 64)
    };
  }

  function docSignature(obj) {
    const str = JSON.stringify(obj);
    return `${str.length}:${str.slice(0, 80)}:${str.slice(-80)}`;
  }

  function composeAndApplyRemote() {
    if (!remoteCore || !global.MSDevStore?.applyRemoteState) return;
    const meetingsArr = Array.from(remoteMeetings.values()).sort((a, b) => (a.number || 0) - (b.number || 0));
    const delivsArr = Array.from(remoteDeliverables.values()).sort((a, b) => String(b.id || '').localeCompare(String(a.id || '')));
    applyingRemote = true;
    try {
      global.MSDevStore.applyRemoteState({
        ...remoteCore,
        meetings: meetingsArr,
        deliverables: delivsArr
      });
    } finally {
      applyingRemote = false;
    }
  }

  function clearListeners() {
    if (unsubCore) { unsubCore(); unsubCore = null; }
    if (unsubMeetings) { unsubMeetings(); unsubMeetings = null; }
    if (unsubDeliverables) { unsubDeliverables(); unsubDeliverables = null; }
    if (unsubStore) { unsubStore(); unsubStore = null; }
    if (pushTimer) { clearTimeout(pushTimer); pushTimer = null; }
    remoteCore = null;
    remoteMeetings = new Map();
    remoteDeliverables = new Map();
    lastPushedMeetingsSig = new Map();
    lastPushedDelivsSig = new Map();
    initialSyncDone = false;
  }

  async function pushLocalNow(forceAll = false) {
    if (!state.authorized || !state.user || !db || !sdk || !global.MSDevStore) return false;
    const uid = state.user.uid;
    const localState = global.MSDevStore.loadState();
    const corePath = `owners/${uid}/company/core`;
    state.status = 'syncing';
    state.error = '';
    emit();

    try {
      const corePayload = buildCorePayload(localState);
      await sdk.setDoc(sdk.doc(db, 'owners', uid, 'company', 'core'), corePayload);

      const meetings = Array.isArray(localState.meetings) ? localState.meetings : [];
      for (const m of meetings) {
        if (!m?.id) continue;
        const payload = buildMeetingPayload(m, corePayload.updatedAt);
        const sig = docSignature(payload);
        if (forceAll || lastPushedMeetingsSig.get(m.id) !== sig) {
          await sdk.setDoc(sdk.doc(db, 'owners', uid, 'meetings', payload.id), payload);
          lastPushedMeetingsSig.set(payload.id, sig);
        }
      }

      const deliverables = Array.isArray(localState.deliverables) ? localState.deliverables : [];
      for (const d of deliverables) {
        if (!d?.id) continue;
        const payload = buildDeliverablePayload(d, corePayload.updatedAt);
        const sig = docSignature(payload);
        if (forceAll || lastPushedDelivsSig.get(d.id) !== sig) {
          await sdk.setDoc(sdk.doc(db, 'owners', uid, 'deliverables', payload.id), payload);
          lastPushedDelivsSig.set(payload.id, sig);
        }
      }

      state.status = 'synced';
      state.lastSyncedAt = new Date().toISOString();
      state.error = '';
      emit();
      return true;
    } catch (err) {
      logFirestoreError('write', corePath, err);
      state.status = err?.code === 'unavailable' ? 'offline' : 'error';
      state.error = friendlyFirestoreError(err);
      emit();
      return false;
    }
  }

  async function pullRemoteNow() {
    if (!state.authorized || !state.user || !db || !sdk) return false;
    const uid = state.user.uid;
    state.status = 'syncing';
    state.error = '';
    emit();
    try {
      const coreSnap = await sdk.getDoc(sdk.doc(db, 'owners', uid, 'company', 'core'));
      if (!coreSnap.exists()) {
        // Cloud is empty -> upload local state as initial seed
        return await pushLocalNow(true);
      }
      remoteCore = coreSnap.data();

      const mSnap = await sdk.getDocs(sdk.collection(db, 'owners', uid, 'meetings'));
      remoteMeetings = new Map();
      mSnap.forEach(docSnap => {
        const data = docSnap.data();
        remoteMeetings.set(docSnap.id, data);
        lastPushedMeetingsSig.set(docSnap.id, docSignature(buildMeetingPayload(data, data.updatedAt)));
      });

      const dSnap = await sdk.getDocs(sdk.collection(db, 'owners', uid, 'deliverables'));
      remoteDeliverables = new Map();
      dSnap.forEach(docSnap => {
        const data = docSnap.data();
        remoteDeliverables.set(docSnap.id, data);
        lastPushedDelivsSig.set(docSnap.id, docSignature(buildDeliverablePayload(data, data.updatedAt)));
      });

      composeAndApplyRemote();
      state.status = 'synced';
      state.lastSyncedAt = new Date().toISOString();
      state.error = '';
      emit();
      return true;
    } catch (err) {
      logFirestoreError('get', `owners/${uid}/company/core`, err);
      state.status = err?.code === 'unavailable' ? 'offline' : 'error';
      state.error = friendlyFirestoreError(err);
      emit();
      return false;
    }
  }

  function schedulePush() {
    if (!state.authorized || applyingRemote || !initialSyncDone) return;
    clearTimeout(pushTimer);
    pushTimer = setTimeout(() => { pushLocalNow(false); }, 350);
  }

  async function startSyncForOwner(user) {
    clearListeners();
    const uid = user.uid;
    state.status = 'syncing';
    state.error = '';
    emit();

    // Perform smart initial sync first (compare timestamps; seed cloud if empty)
    try {
      const coreRef = sdk.doc(db, 'owners', uid, 'company', 'core');
      const coreSnap = await sdk.getDoc(coreRef);
      const localState = global.MSDevStore.loadState();

      if (!coreSnap.exists()) {
        await pushLocalNow(true);
      } else {
        const cloudData = coreSnap.data();
        const cloudTime = Date.parse(cloudData.updatedAt || '') || 0;
        const localTime = Date.parse(localState.updatedAt || '') || 0;
        const localIsSubstantial = (localState.meetings?.length || 0) > 1
          || (localState.deliverables?.length || 0) > 0
          || (localState.activeMeeting?.transcript?.length || 0) > 0;

        if (cloudTime >= localTime || !localIsSubstantial) {
          await pullRemoteNow();
        } else {
          await pushLocalNow(true);
        }
      }
      initialSyncDone = true;
    } catch (err) {
      logFirestoreError('get', `owners/${uid}/company/core`, err);
      state.status = err?.code === 'unavailable' ? 'offline' : 'error';
      state.error = friendlyFirestoreError(err);
      emit();
      if (err?.code === 'permission-denied') return;
    }

    // Real-time listeners (Phone <-> PC instant sync)
    unsubMeetings = sdk.onSnapshot(
      sdk.collection(db, 'owners', uid, 'meetings'),
      (snap) => {
        if (!snap.metadata.hasPendingWrites) {
          let changed = false;
          snap.docChanges().forEach(ch => {
            if (ch.type === 'removed') {
              remoteMeetings.delete(ch.doc.id);
              lastPushedMeetingsSig.delete(ch.doc.id);
            } else {
              const data = ch.doc.data();
              remoteMeetings.set(ch.doc.id, data);
              lastPushedMeetingsSig.set(ch.doc.id, docSignature(buildMeetingPayload(data, data.updatedAt)));
            }
            changed = true;
          });
          if (changed && remoteCore) composeAndApplyRemote();
        }
      },
      (err) => {
        logFirestoreError('list', `owners/${uid}/meetings`, err);
      }
    );

    unsubDeliverables = sdk.onSnapshot(
      sdk.collection(db, 'owners', uid, 'deliverables'),
      (snap) => {
        if (!snap.metadata.hasPendingWrites) {
          let changed = false;
          snap.docChanges().forEach(ch => {
            if (ch.type === 'removed') {
              remoteDeliverables.delete(ch.doc.id);
              lastPushedDelivsSig.delete(ch.doc.id);
            } else {
              const data = ch.doc.data();
              remoteDeliverables.set(ch.doc.id, data);
              lastPushedDelivsSig.set(ch.doc.id, docSignature(buildDeliverablePayload(data, data.updatedAt)));
            }
            changed = true;
          });
          if (changed && remoteCore) composeAndApplyRemote();
        }
      },
      (err) => {
        logFirestoreError('list', `owners/${uid}/deliverables`, err);
      }
    );

    unsubCore = sdk.onSnapshot(
      sdk.doc(db, 'owners', uid, 'company', 'core'),
      (snap) => {
        if (!snap.exists() || snap.metadata.hasPendingWrites) return;
        const data = snap.data();
        const localTime = Date.parse(global.MSDevStore.loadState().updatedAt || '') || 0;
        const cloudTime = Date.parse(data.updatedAt || '') || 0;
        remoteCore = data;
        if (cloudTime > localTime) {
          composeAndApplyRemote();
          state.status = 'synced';
          state.lastSyncedAt = new Date().toISOString();
          state.error = '';
          emit();
        }
      },
      (err) => {
        logFirestoreError('get', `owners/${uid}/company/core`, err);
        state.status = err?.code === 'unavailable' ? 'offline' : 'error';
        state.error = friendlyFirestoreError(err);
        emit();
      }
    );

    if (global.MSDevStore?.subscribe) {
      unsubStore = global.MSDevStore.subscribe((kind) => {
        if (kind === 'state') schedulePush();
      });
    }
  }

  async function init() {
    if (initPromise) return initPromise;
    initPromise = (async () => {
      if (!state.configured) {
        state.status = 'error';
        state.error = 'Firebase config missing.';
        emit();
        return getState();
      }
      try {
        const [appMod, authMod, fsMod] = await Promise.all([
          import(`${BASE_CDN}/firebase-app.js`),
          import(`${BASE_CDN}/firebase-auth.js`),
          import(`${BASE_CDN}/firebase-firestore.js`)
        ]);
        sdk = { ...appMod, ...authMod, ...fsMod };
        app = sdk.initializeApp(cfg);
        auth = sdk.getAuth(app);
        db = sdk.getFirestore(app);
        await sdk.setPersistence(auth, sdk.browserLocalPersistence).catch(() => {});

        state.ready = true;
        emit();

        sdk.getRedirectResult(auth).catch((err) => {
          state.error = friendlyAuthError(err);
          emit();
        });

        sdk.onAuthStateChanged(auth, async (user) => {
          if (!user) {
            clearListeners();
            state.user = null;
            state.authorized = false;
            state.status = 'signed_out';
            emit();
            return;
          }

          const email = String(user.email || '').toLowerCase();
          if (email !== OWNER_EMAIL || !user.emailVerified) {
            clearListeners();
            state.user = user;
            state.authorized = false;
            state.status = 'denied';
            state.error = `Access Denied: "${email}" Owner account එක නෙවෙයි. (${OWNER_EMAIL} එකෙන් login වෙන්න.)`;
            emit();
            try { await sdk.signOut(auth); } catch {}
            return;
          }

          state.user = user;
          state.authorized = true;
          state.error = '';
          emit();
          await startSyncForOwner(user);
        });
      } catch (err) {
        state.status = 'offline';
        state.error = `Firebase SDK load failed (check internet): ${err?.message || err}`;
        emit();
      }
      return getState();
    })();
    return initPromise;
  }

  async function signInWithGoogle() {
    await init();
    if (!auth || !sdk) return;
    state.status = 'signing_in';
    state.error = '';
    emit();
    const provider = new sdk.GoogleAuthProvider();
    provider.setCustomParameters({ prompt: 'select_account', login_hint: OWNER_EMAIL });
    try {
      await sdk.signInWithPopup(auth, provider);
    } catch (err) {
      if (err?.code === 'auth/popup-blocked') {
        await sdk.signInWithRedirect(auth, provider);
        return;
      }
      state.status = 'signed_out';
      state.error = friendlyAuthError(err);
      emit();
    }
  }

  async function signOutOwner() {
    clearListeners();
    if (auth && sdk) {
      try { await sdk.signOut(auth); } catch {}
    }
    state.user = null;
    state.authorized = false;
    state.status = 'signed_out';
    state.error = '';
    emit();
  }

  global.MSDevCloud = {
    init,
    getState,
    subscribe,
    signInWithGoogle,
    signOutOwner,
    pushLocalNow,
    pullRemoteNow
  };

  // Auto-initialize once DOM is ready so header pill updates automatically
  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', () => { init(); });
  } else {
    init();
  }
})(window);
