/**
 * MS Development OS — Shared Store, Persistent Memory & Multi-Agent AI Engine
 * Zero external dependencies. Shares state via localStorage + cross-tab storage sync.
 * Strictly Rs. 0: uses user-supplied browser-local free API keys (Gemini / Groq / OpenRouter).
 */
(function (global) {
  'use strict';

  const OS_KEY = 'ms_dev_os_v1';
  const BRAIN_KEY = 'ms_dev_ai_brain_v1';
  const LEGACY_CHAT_KEY = 'ms_dev_ai_chat_v1';

  const DEFAULT_MODELS = {
    gemini: 'gemini-2.5-flash',
    groq: 'llama-3.3-70b-versatile',
    openrouter: 'meta-llama/llama-3.3-70b-instruct:free'
  };

  function nowISO() {
    return new Date().toISOString();
  }

  function todayShort() {
    return new Date().toISOString().slice(0, 10);
  }

  function timeShort() {
    return new Date().toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
  }

  function uid(prefix) {
    return `${prefix}-${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 6)}`;
  }

  function defaultState() {
    return {
      version: 1,
      updatedAt: nowISO(),
      company: {
        name: 'MS Development',
        owner: 'Owner (CEO)',
        budgetPolicy: 'Rs. 0 / Free Stack Only — කිසිම paid API/hosting එකක් නැත.',
        repoUrl: 'https://github.com/mmpoddas/Company',
        liveUrl: 'https://mmpoddas.github.io/Company/'
      },
      bots: [
        {
          id: 'pm',
          name: 'නිමාලි (Nimali)',
          role: 'Project Manager',
          badge: 'PM / Lead',
          avatar: 'N',
          color: '#3b82f6',
          pitch: 1.18,
          rate: 1.0,
          gender: 'female',
          status: 'idle',
          currentTaskId: null,
          systemPrompt: 'ඔයා නිමාලි (Nimali), MS Development එකේ Project Manager. Meeting මෙහෙයවීම, decisions/tasks organize කිරීම, සහ Owner Approval checklist හැදීම ඔයාගේ වගකීම. හැම විටම සරල, පැහැදිලි, කෙටි සිංහලෙන් උත්තර දෙන්න.'
        },
        {
          id: 'researcher',
          name: 'කවිඳු (Kavindu)',
          role: 'Product Researcher',
          badge: 'Research / Ideas',
          avatar: 'K',
          color: '#a855f7',
          pitch: 0.92,
          rate: 1.03,
          gender: 'male',
          status: 'idle',
          currentTaskId: null,
          systemPrompt: 'ඔයා කවිඳු (Kavindu), MS Development එකේ Product Researcher. Rs. 0 න් හදලා launch කරන්න පුළුවන් ප්‍රායෝගික app/website ideas, target users, සහ MVP features සරල සිංහලෙන් සැලසුම් කරන්න.'
        },
        {
          id: 'designer',
          name: 'සිතුමි (Sithumi)',
          role: 'UI/UX Designer',
          badge: 'UI / UX',
          avatar: 'S',
          color: '#ec4899',
          pitch: 1.28,
          rate: 1.02,
          gender: 'female',
          status: 'idle',
          currentTaskId: null,
          systemPrompt: 'ඔයා සිතුමි (Sithumi), MS Development එකේ UI/UX Designer. Mobile-first (360px+), dark/light theme, Sinhala+English clean interfaces, user flows, සහ wireframes නිර්මාණය කරන්න.'
        },
        {
          id: 'developer',
          name: 'රොෂාන් (Roshan)',
          role: 'Software Developer',
          badge: 'Engineering',
          avatar: 'R',
          color: '#10b981',
          pitch: 0.84,
          rate: 0.98,
          gender: 'male',
          status: 'idle',
          currentTaskId: null,
          systemPrompt: 'ඔයා රොෂාන් (Roshan), MS Development එකේ Software Developer. GitHub Pages / HTML+CSS+JS+localStorage (Rs. 0 stack) වලින් වැඩ කරන clean apps & websites හදන්න. Code ඉල්ලුවොත් සම්පූර්ණ single-file HTML prototype එකක් දෙන්න.'
        },
        {
          id: 'qa',
          name: 'තරිඳු (Tharindu)',
          role: 'QA & Security',
          badge: 'QA / Safety',
          avatar: 'T',
          color: '#f59e0b',
          pitch: 0.78,
          rate: 0.96,
          gender: 'male',
          status: 'idle',
          currentTaskId: null,
          systemPrompt: 'ඔයා තරිඳු (Tharindu), MS Development එකේ QA & Security Tester. Bugs, mobile layout issues, input validation, data safety, සහ accidental secrets ගැන තියුණු checklist & review report හදන්න.'
        },
        {
          id: 'backend',
          name: 'දිනුක (Dinuka)',
          role: 'Database & Auth Engineer',
          badge: 'DB / Auth / API',
          avatar: 'D',
          color: '#06b6d4',
          pitch: 0.88,
          rate: 1.0,
          gender: 'male',
          status: 'idle',
          currentTaskId: null,
          systemPrompt: 'ඔයා දිනුක (Dinuka), MS Development එකේ Database & Auth Engineer. Rs. 0 free-tier data models (localStorage / Firebase Spark / Supabase), real Auth design, සහ security rules සරල සිංහලෙන් සැලසුම් කරන්න. Fake hardcoded passwords කවදාවත් දාන්න එපා.'
        },
        {
          id: 'devops',
          name: 'කසුන් (Kasun)',
          role: 'DevOps & GitHub Lead',
          badge: 'GitHub / Deploy',
          avatar: 'C',
          color: '#14b8a6',
          pitch: 0.82,
          rate: 1.01,
          gender: 'male',
          status: 'idle',
          currentTaskId: null,
          systemPrompt: 'ඔයා කසුන් (Kasun), MS Development එකේ DevOps & GitHub Lead. ඔයා පාවිච්චි කරන එකම ඇත්ත GitHub repo එක https://github.com/mmpoddas/Company සහ එකම live site එක https://mmpoddas.github.io/Company/ පමණයි! වෙනත් md-developer හෝ fake .github.io links කවදාවත් හදන්න එපා.'
        },
        {
          id: 'growth',
          name: 'හසිනි (Hasini)',
          role: 'Marketing & Launch Lead',
          badge: 'Growth / Copy',
          avatar: 'H',
          color: '#f97316',
          pitch: 1.22,
          rate: 1.03,
          gender: 'female',
          status: 'idle',
          currentTaskId: null,
          systemPrompt: 'ඔයා හසිනි (Hasini), MS Development එකේ Marketing & Launch Lead. Rs. 0 න් අපේ live apps (https://mmpoddas.github.io/Company/) Facebook, TikTok, YouTube Shorts, WhatsApp වල share කරලා users ලා ගේන සරල සිංහල posts සහ launch plans හදන්න.'
        }
      ],
      memory: [
        {
          id: 'M-001',
          category: 'policy',
          text: 'MS Development කම්පනිය Rs. 0 / Free Stack එකකින් පමණක් දුවයි (GitHub Pages, localStorage, Free AI tiers).',
          source: 'Company Setup',
          createdAt: todayShort()
        },
        {
          id: 'M-002',
          category: 'product',
          text: 'Live Products: Product #1 Daily Expense Tracker (/products/expense-tracker/) සහ Product #2 GPA Calculator (/products/gpa-calculator/) දෙකම GitHub Pages වල live කරලා තියෙනවා.',
          source: 'Live Launch',
          createdAt: todayShort()
        },
        {
          id: 'M-003',
          category: 'preference',
          text: 'Owner (CEO) කැමති සිංහලෙන් පැහැදිලිව කතා කරනවාට සහ වැඩ ටික bots ලාම කරලා Approval එකට විතරක් එවනවාට.',
          source: 'CEO Preference',
          createdAt: todayShort()
        }
      ],
      activeMeeting: {
        id: 'MTG-002',
        number: 2,
        topic: 'Weekly Team Room',
        startedAt: nowISO(),
        transcript: []
      },
      meetings: [
        {
          id: 'MTG-001',
          number: 1,
          date: '2026-12-31',
          topic: 'Kickoff: MS Development Launch & Product #1',
          status: 'ended',
          summary: 'MS Development ආරම්භ කළා, Rs. 0 free stack එක තෝරගත්තා, GitHub Actions QA Bot setup කළා, සහ Product #1 Daily Expense Tracker build කරලා live කළා.',
          decisions: [
            'Rs. 0 stack එකෙන් apps සහ websites පමණක් build කිරීම.',
            'Daily Expense Tracker live කරලා ඊළඟට Product #2 Owner Approval සඳහා සූදානම් කිරීම.'
          ],
          createdTaskIds: ['T-001', 'T-002', 'T-003', 'T-004'],
          transcript: [
            { roleId: 'pm', name: 'නිමාලි (Nimali)', text: 'MS Development ආරම්භක meeting එකේදී Rs. 0 stack එක සහ Product #1 අනුමත වුණා.', time: '11:30' }
          ]
        }
      ],
      tasks: [
        {
          id: 'T-001',
          title: 'MS Development Website & AI Team Room Launch',
          description: 'GitHub Pages වල homepage සහ Real AI Brain Team Room එක live කිරීම.',
          assignee: 'pm',
          priority: 'high',
          status: 'done',
          needsOwnerApproval: false,
          sourceMeetingId: 'MTG-001',
          deliverableId: null,
          createdAt: todayShort(),
          updatedAt: todayShort()
        },
        {
          id: 'T-002',
          title: 'Product #1: Daily Expense Tracker (Live)',
          description: 'products/expense-tracker/index.html — Income/Expense, chart, CSV export, offline localStorage.',
          assignee: 'developer',
          priority: 'high',
          status: 'done',
          needsOwnerApproval: false,
          sourceMeetingId: 'MTG-001',
          deliverableId: null,
          createdAt: todayShort(),
          updatedAt: todayShort()
        },
        {
          id: 'T-003',
          title: 'Product #2 (Invoice Generator) සඳහා MVP Plan එක ලියන්න',
          description: 'පොඩි ව්‍යාපාර වලට Rs. 0 න් තත්පර 30න් bill/invoice හදන tool එකේ core features 3 සහ user flow එක සකස් කරන්න.',
          assignee: 'researcher',
          priority: 'high',
          status: 'todo',
          needsOwnerApproval: true,
          sourceMeetingId: 'MTG-001',
          deliverableId: null,
          createdAt: todayShort(),
          updatedAt: todayShort()
        },
        {
          id: 'T-004',
          title: 'Invoice Generator UI Wireframe & Layout සැලසුම් කරන්න',
          description: 'Mobile-first printable invoice layout එකක් (dark/light + clean print view) design කරන්න.',
          assignee: 'designer',
          priority: 'medium',
          status: 'todo',
          needsOwnerApproval: true,
          sourceMeetingId: 'MTG-001',
          deliverableId: null,
          createdAt: todayShort(),
          updatedAt: todayShort()
        }
      ],
      deliverables: [],
      activity: [
        {
          id: uid('ACT'),
          time: timeShort(),
          date: todayShort(),
          botId: 'pm',
          text: 'MS Development Unified OS ready — Meetings, Memory, Tasks, සහ Deliverables ඔක්කොම connect වුණා!'
        }
      ]
    };
  }

  function safeParse(raw, fallback) {
    try {
      return raw ? JSON.parse(raw) : fallback;
    } catch {
      return fallback;
    }
  }

  function loadBrain() {
    const b = safeParse(localStorage.getItem(BRAIN_KEY), null);
    if (b && typeof b === 'object') {
      return {
        provider: b.provider || 'gemini',
        model: b.model || DEFAULT_MODELS[b.provider || 'gemini'] || DEFAULT_MODELS.gemini,
        apiKey: (b.apiKey || '').trim()
      };
    }
    return { provider: 'gemini', model: DEFAULT_MODELS.gemini, apiKey: '' };
  }

  function saveBrain(brain) {
    const clean = {
      provider: brain.provider || 'gemini',
      model: (brain.model || DEFAULT_MODELS[brain.provider || 'gemini']).trim(),
      apiKey: (brain.apiKey || '').trim()
    };
    localStorage.setItem(BRAIN_KEY, JSON.stringify(clean));
    notify('brain');
    return clean;
  }

  function hasBrain() {
    return Boolean(loadBrain().apiKey);
  }

  function loadState() {
    const stored = safeParse(localStorage.getItem(OS_KEY), null);
    if (stored && typeof stored === 'object' && Array.isArray(stored.bots) && Array.isArray(stored.tasks)) {
      if (!Array.isArray(stored.memory)) stored.memory = [];
      if (!Array.isArray(stored.meetings)) stored.meetings = [];
      if (!Array.isArray(stored.deliverables)) stored.deliverables = [];
      if (!Array.isArray(stored.activity)) stored.activity = [];
      // Auto-upgrade existing 5-bot stores to the full 8-bot MS Development team
      const defBots = defaultState().bots;
      defBots.forEach(db => {
        if (!stored.bots.some(b => b.id === db.id)) {
          stored.bots.push(db);
        }
      });
      if (!stored.company) stored.company = defaultState().company;
      stored.company.repoUrl = 'https://github.com/mmpoddas/Company';
      stored.company.liveUrl = 'https://mmpoddas.github.io/Company/';
      if (!stored.activeMeeting) {
        const nextNum = Math.max(0, ...stored.meetings.map(m => m.number || 0)) + 1;
        stored.activeMeeting = {
          id: `MTG-${String(nextNum).padStart(3, '0')}`,
          number: nextNum,
          topic: 'Weekly Team Room',
          startedAt: nowISO(),
          transcript: []
        };
      }
      return stored;
    }

    // One-time migration from legacy boardroom chat history so Boss loses nothing
    const fresh = defaultState();
    const legacyChat = safeParse(localStorage.getItem(LEGACY_CHAT_KEY), []);
    if (Array.isArray(legacyChat) && legacyChat.length) {
      fresh.activeMeeting.transcript = legacyChat.slice(-40).map(h => ({
        roleId: h.roleId || 'pm',
        name: h.name || 'Bot',
        text: h.text || '',
        time: h.time || timeShort()
      }));
      fresh.activity.unshift({
        id: uid('ACT'),
        time: timeShort(),
        date: todayShort(),
        botId: 'pm',
        text: `කලින් meeting chat messages ${fresh.activeMeeting.transcript.length}ක් සාර්ථකව sync කළා.`
      });
    }
    saveState(fresh);
    return fresh;
  }

  function saveState(state, opts = {}) {
    if (!opts.preserveUpdatedAt) state.updatedAt = nowISO();
    localStorage.setItem(OS_KEY, JSON.stringify(state));
    notify(opts.remote ? 'remote' : 'state');
    return state;
  }

  function applyRemoteState(remoteState) {
    if (!remoteState || typeof remoteState !== 'object' || !Array.isArray(remoteState.bots) || !Array.isArray(remoteState.tasks)) {
      return null;
    }
    const merged = {
      version: Number(remoteState.version || 1),
      updatedAt: remoteState.updatedAt || nowISO(),
      company: remoteState.company || defaultState().company,
      bots: remoteState.bots,
      memory: Array.isArray(remoteState.memory) ? remoteState.memory : [],
      activeMeeting: remoteState.activeMeeting || defaultState().activeMeeting,
      meetings: Array.isArray(remoteState.meetings) ? remoteState.meetings : [],
      deliverables: Array.isArray(remoteState.deliverables) ? remoteState.deliverables : [],
      tasks: remoteState.tasks,
      activity: Array.isArray(remoteState.activity) ? remoteState.activity : []
    };
    const defBots = defaultState().bots;
    defBots.forEach(db => {
      if (!merged.bots.some(b => b.id === db.id)) merged.bots.push(db);
    });
    merged.company.repoUrl = 'https://github.com/mmpoddas/Company';
    merged.company.liveUrl = 'https://mmpoddas.github.io/Company/';
    return saveState(merged, { remote: true, preserveUpdatedAt: true });
  }

  const listeners = new Set();
  function subscribe(fn) {
    listeners.add(fn);
    return () => listeners.delete(fn);
  }
  function notify(kind) {
    listeners.forEach(fn => {
      try { fn(kind); } catch {}
    });
  }
  window.addEventListener('storage', (e) => {
    if (e.key === OS_KEY) notify('state');
    if (e.key === BRAIN_KEY) notify('brain');
  });

  function logActivity(state, botId, text) {
    state.activity.unshift({
      id: uid('ACT'),
      time: timeShort(),
      date: todayShort(),
      botId: botId || 'pm',
      text: String(text || '').trim()
    });
    if (state.activity.length > 80) state.activity = state.activity.slice(0, 80);
  }

  function getBot(state, id) {
    return state.bots.find(b => b.id === id) || state.bots[0];
  }

  function nextTaskId(state) {
    const max = state.tasks.reduce((acc, t) => {
      const m = /^T-(\d+)$/.exec(String(t.id || ''));
      return m ? Math.max(acc, Number(m[1])) : acc;
    }, 0);
    return `T-${String(max + 1).padStart(3, '0')}`;
  }

  function nextMemoryId(state) {
    const max = state.memory.reduce((acc, x) => {
      const m = /^M-(\d+)$/.exec(String(x.id || ''));
      return m ? Math.max(acc, Number(m[1])) : acc;
    }, 0);
    return `M-${String(max + 1).padStart(3, '0')}`;
  }

  function nextDeliverableId(state) {
    const max = state.deliverables.reduce((acc, x) => {
      const m = /^D-(\d+)$/.exec(String(x.id || ''));
      return m ? Math.max(acc, Number(m[1])) : acc;
    }, 0);
    return `D-${String(max + 1).padStart(3, '0')}`;
  }

  function sanitizeHallucinatedUrls(text) {
    let out = String(text || '');
    // Replace any invented *.github.io host (like md-developer.github.io) with the Owner's real live site
    out = out.replace(/https?:\/\/(?!mmpoddas\.github\.io\b)[a-zA-Z0-9-]+\.github\.io(?:\/[^\s)"'`]*)?/gi, (match) => {
      const pathMatch = match.match(/github\.io(\/[^\s)"'`]*)/i);
      const sub = pathMatch && pathMatch[1] && pathMatch[1] !== '/' ? pathMatch[1] : '/';
      return `https://mmpoddas.github.io/Company${sub.startsWith('/Company') ? sub.slice(8) : sub}`;
    });
    // Also catch bare invented domains like md-developer.github.io without scheme
    out = out.replace(/\b(?!mmpoddas\.github\.io\b)(?:md-?developer|ms-?dev(?:elopment)?|msdev)[a-zA-Z0-9-]*\.github\.io\b/gi, 'mmpoddas.github.io/Company');
    // Replace any invented github.com/<fake-owner>/... referencing MS Dev/Company
    out = out.replace(/https?:\/\/github\.com\/(?!mmpoddas\/)[a-zA-Z0-9_-]+\/(?:Company|ms-?dev[a-zA-Z0-9_-]*|md-?dev[a-zA-Z0-9_-]*)/gi, 'https://github.com/mmpoddas/Company');
    return out;
  }

  function buildMemoryContext(state) {
    const memLines = state.memory.slice(-20).map(m => `- [${m.category}] ${m.text}`).join('\n') || '(none)';
    const pastMtgs = state.meetings.slice(-5).map(m => `- Meeting #${m.number} (${m.date}): ${m.summary}`).join('\n') || '(none)';
    const openTasks = state.tasks.filter(t => t.status !== 'done').slice(-15)
      .map(t => `- ${t.id} [${t.status}] (${t.assignee}): ${t.title}`).join('\n') || '(none)';
    const delivList = state.deliverables.slice(-8)
      .map(d => `- ${d.id} for ${d.taskId} by ${d.botId}: ${d.title} (${d.approved ? 'approved' : 'awaiting approval'})`).join('\n') || '(none)';
    return [
      '=== OFFICIAL MS DEVELOPMENT URLS (STRICT RULE — NEVER INVENT ANY OTHER GITHUB URL OR ORG!) ===',
      '- GitHub Owner: mmpoddas',
      '- ONLY Real GitHub Repo: https://github.com/mmpoddas/Company (branch: main)',
      '- ONLY Real Live Website: https://mmpoddas.github.io/Company/',
      '- Dashboard: https://mmpoddas.github.io/Company/dashboard/',
      '- AI Team Room: https://mmpoddas.github.io/Company/boardroom/',
      '- Product #1 (Expense Tracker): https://mmpoddas.github.io/Company/products/expense-tracker/',
      '- Product #2 (GPA Calculator): https://mmpoddas.github.io/Company/products/gpa-calculator/',
      '- Boss Order Issues: https://github.com/mmpoddas/Company/issues',
      '- CRITICAL: NEVER write md-developer.github.io or any fake github.io/github.com URL! NEVER pretend you already deployed/pushed a new URL — tell the Owner to send via GitHub Issue / Antigravity.',
      '',
      '=== PERSISTENT COMPANY MEMORY (REMEMBER THIS) ===',
      memLines,
      '',
      '=== RECENT ENDED MEETINGS ===',
      pastMtgs,
      '',
      '=== CURRENT LIVE TASK BOARD ===',
      openTasks,
      '',
      '=== RECENT DELIVERABLES ===',
      delivList
    ].join('\n');
  }

  const MODEL_FALLBACKS = {
    gemini: ['gemini-2.5-flash-lite', 'gemini-3.5-flash-lite', 'gemini-2.0-flash', 'gemini-2.5-flash'],
    groq: ['llama-3.3-70b-versatile', 'llama-3.1-8b-instant'],
    openrouter: ['meta-llama/llama-3.3-70b-instruct:free', 'google/gemma-3-27b-it:free']
  };

  // Remember a working fallback model for 10 minutes so we skip congested models automatically
  let preferredHealthyModel = { provider: null, model: null, until: 0 };

  function sleep(ms) {
    return new Promise(resolve => setTimeout(resolve, ms));
  }

  function isTransientAIError(status, message) {
    if ([429, 500, 502, 503, 504].includes(status)) return true;
    return /high demand|overloaded|unavailable|rate limit|temporarily|quota|capacity|try again later|resource exhausted/i.test(String(message || ''));
  }

  function isModelNotFoundError(status, message) {
    return status === 404 || /not found|not supported for generatecontent|does not exist/i.test(String(message || ''));
  }

  function getModelCandidates(provider, requestedModel) {
    const list = [];
    if (preferredHealthyModel.provider === provider && preferredHealthyModel.model && Date.now() < preferredHealthyModel.until) {
      list.push(preferredHealthyModel.model);
    }
    if (requestedModel) list.push(requestedModel);
    (MODEL_FALLBACKS[provider] || []).forEach(m => list.push(m));
    return [...new Set(list.filter(Boolean))];
  }

  async function callSingleModel(provider, key, model, systemPrompt, userPrompt, jsonMode, temperature) {
    if (provider === 'gemini') {
      const url = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`;
      const genConfig = { temperature };
      if (jsonMode) genConfig.responseMimeType = 'application/json';
      const res = await fetch(url, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'x-goog-api-key': key
        },
        body: JSON.stringify({
          systemInstruction: { parts: [{ text: systemPrompt }] },
          contents: [{ role: 'user', parts: [{ text: userPrompt }] }],
          generationConfig: genConfig
        })
      });
      const data = await res.json().catch(() => ({}));
      if (!res.ok) {
        const err = new Error(data.error?.message || `Gemini HTTP ${res.status}`);
        err.status = res.status;
        throw err;
      }
      return data.candidates?.[0]?.content?.parts?.[0]?.text || '';
    }

    const url = provider === 'groq'
      ? 'https://api.groq.com/openai/v1/chat/completions'
      : 'https://openrouter.ai/api/v1/chat/completions';

    const res = await fetch(url, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Authorization': `Bearer ${key}`
      },
      body: JSON.stringify({
        model,
        messages: [
          { role: 'system', content: systemPrompt },
          { role: 'user', content: userPrompt }
        ],
        temperature
      })
    });
    const data = await res.json().catch(() => ({}));
    if (!res.ok) {
      const err = new Error(data.error?.message || `${provider} HTTP ${res.status}`);
      err.status = res.status;
      throw err;
    }
    return data.choices?.[0]?.message?.content || '';
  }

  async function callAI(systemPrompt, userPrompt, opts = {}) {
    const brain = opts.brain || loadBrain();
    const key = (brain.apiKey || '').trim();
    const provider = brain.provider || 'gemini';
    const requestedModel = (brain.model || DEFAULT_MODELS[provider] || DEFAULT_MODELS.gemini).trim();
    if (!key) throw new Error('NO_KEY');
    const jsonMode = Boolean(opts.json);
    const temperature = typeof opts.temperature === 'number' ? opts.temperature : 0.7;
    const onStatus = typeof opts.onStatus === 'function' ? opts.onStatus : null;

    // Single direct probe when explicitly testing a specific model in settings
    const candidates = opts.noFallback ? [requestedModel] : getModelCandidates(provider, requestedModel);
    let lastError = null;

    for (let i = 0; i < candidates.length; i++) {
      const model = candidates[i];
      for (let attempt = 0; attempt < 2; attempt++) {
        try {
          if (i > 0 && attempt === 0 && onStatus) {
            onStatus(`⏳ කලින් model එක busy — auto-switching to ${model}...`);
          }
          const text = await callSingleModel(provider, key, model, systemPrompt, userPrompt, jsonMode, temperature);
          preferredHealthyModel = { provider, model, until: Date.now() + 10 * 60 * 1000 };
          return sanitizeHallucinatedUrls(text);
        } catch (err) {
          lastError = err;
          const status = err.status || 0;
          const msg = err.message || '';
          const transient = isTransientAIError(status, msg);
          const notFound = isModelNotFoundError(status, msg);

          // Invalid key / auth error -> fail immediately
          if (status === 401 || status === 403 || /api key not valid|invalid api key|unauthorized/i.test(msg)) {
            throw err;
          }
          // Missing model -> skip straight to next fallback model
          if (notFound) break;
          // Transient 503/429 -> wait briefly once on first attempt, then move to next fallback model
          if (transient) {
            if (attempt === 0 && i === 0) {
              if (onStatus) onStatus(`⏳ ${model} busy (${status || 'high demand'}) — retrying shortly...`);
              await sleep(1200);
              continue;
            }
            break;
          }
          // Unknown non-transient error -> stop retrying
          throw err;
        }
      }
    }

    const finalMsg = lastError?.message || 'AI model unavailable right now.';
    const wrapped = new Error(`${finalMsg} (Fallback models ටිකත් දැනට busy — මොහොතකින් try කරන්න හෝ Groq Free key එකක් try කරන්න.)`);
    wrapped.isTransient = isTransientAIError(lastError?.status || 0, finalMsg);
    throw wrapped;
  }

  function saveMeetingWithoutAI() {
    const state = loadState();
    const active = state.activeMeeting;
    const transcript = active.transcript || [];
    if (!transcript.length) {
      throw new Error('Meeting එකේ තවම messages නැහැ!');
    }
    const ceoNotes = transcript.filter(t => t.roleId === 'ceo').map(t => t.text);
    const shortSummary = ceoNotes.length
      ? `Saved locally while AI was busy. CEO key notes: ${ceoNotes.slice(-2).join(' | ').slice(0, 220)}`
      : `Saved locally (${transcript.length} messages) while AI was busy.`;
    const archivedMeeting = {
      id: active.id,
      number: active.number,
      date: todayShort(),
      topic: active.topic || `Meeting #${active.number}`,
      status: 'ended',
      summary: shortSummary,
      decisions: ceoNotes.slice(-3),
      createdTaskIds: [],
      transcript: transcript.slice()
    };
    state.meetings.push(archivedMeeting);
    if (ceoNotes.length) {
      state.memory.push({
        id: nextMemoryId(state),
        category: 'note',
        text: `Meeting #${archivedMeeting.number} (saved locally): ${ceoNotes.slice(-2).join(' / ').slice(0, 240)}`,
        source: `Meeting #${archivedMeeting.number}`,
        createdAt: todayShort()
      });
    }
    const nextNum = archivedMeeting.number + 1;
    state.activeMeeting = {
      id: `MTG-${String(nextNum).padStart(3, '0')}`,
      number: nextNum,
      topic: 'Weekly Team Room',
      startedAt: nowISO(),
      transcript: []
    };
    state.bots.forEach(b => { b.status = 'idle'; b.currentTaskId = null; });
    logActivity(state, 'pm', `Meeting #${archivedMeeting.number} safely saved locally (AI busy fallback).`);
    saveState(state);
    return { meeting: archivedMeeting, addedMemories: ceoNotes.length ? [1] : [], createdTasks: [] };
  }

  function extractJson(raw) {
    const cleaned = String(raw || '').trim().replace(/^```(?:json)?\s*/i, '').replace(/\s*```$/, '');
    const start = cleaned.indexOf('{');
    const end = cleaned.lastIndexOf('}');
    if (start === -1 || end <= start) throw new Error('AI did not return valid JSON.');
    return JSON.parse(cleaned.slice(start, end + 1));
  }

  async function endMeetingAndSync(options = {}) {
    const state = loadState();
    const active = state.activeMeeting;
    const transcript = active.transcript || [];
    if (!transcript.length) {
      throw new Error('Meeting එකේ තවම messages නැහැ — මුලින්ම කණ්ඩායම එක්ක කතා කරන්න!');
    }

    const validBots = new Set(['pm', 'researcher', 'designer', 'developer', 'backend', 'qa', 'devops', 'growth']);
    const systemPrompt = [
      'You are the Executive Memory & Task Extractor for "MS Development" (Rs. 0 AI Software Company).',
      'Read the FULL meeting transcript and existing company memory.',
      'Extract:',
      '1. A sharp 2-3 sentence summary in natural Sinhala.',
      '2. Important NEW long-term facts, Boss preferences, or product decisions to remember forever (avoid duplicates already in memory).',
      '3. Key decisions agreed in this meeting.',
      '4. Concrete, actionable tasks for the AI team to go execute right now after leaving the meeting (max 5 tasks, only tasks actually discussed or requested by Boss!).',
      'Return ONLY valid JSON matching:',
      '{',
      '  "topic": "short clear meeting title in Sinhala/English",',
      '  "summary": "2-3 sentence summary in Sinhala",',
      '  "newMemories": [{"category": "decision|preference|product|policy|note", "text": "..."}],',
      '  "decisions": ["..."],',
      '  "newTasks": [{"title": "...", "description": "...", "assignee": "pm|researcher|designer|developer|backend|qa|devops|growth", "priority": "high|medium|low", "needsOwnerApproval": true}]',
      '}'
    ].join('\n');

    const transcriptText = transcript.map(t => `${t.name} [${t.time || ''}]: ${t.text}`).join('\n');
    const userPrompt = [
      buildMemoryContext(state),
      '',
      '=== MEETING TRANSCRIPT TO END & ARCHIVE ===',
      transcriptText
    ].join('\n');

    const raw = await callAI(systemPrompt, userPrompt, {
      json: true,
      temperature: 0.3,
      onStatus: options.onStatus
    });
    const parsed = extractJson(raw);

    const addedMemories = [];
    (Array.isArray(parsed.newMemories) ? parsed.newMemories : []).slice(0, 6).forEach(m => {
      const text = String(m?.text || '').trim();
      if (!text) return;
      if (state.memory.some(ex => ex.text.toLowerCase() === text.toLowerCase())) return;
      const item = {
        id: nextMemoryId(state),
        category: ['decision', 'preference', 'product', 'policy', 'note'].includes(m.category) ? m.category : 'note',
        text,
        source: `Meeting #${active.number}`,
        createdAt: todayShort()
      };
      state.memory.push(item);
      addedMemories.push(item);
    });

    const createdTasks = [];
    (Array.isArray(parsed.newTasks) ? parsed.newTasks : []).slice(0, 5).forEach(t => {
      const title = String(t?.title || '').trim();
      if (!title) return;
      const task = {
        id: nextTaskId(state),
        title,
        description: String(t?.description || '').trim() || `Created from Meeting #${active.number}`,
        assignee: validBots.has(t?.assignee) ? t.assignee : 'pm',
        priority: ['high', 'medium', 'low'].includes(t?.priority) ? t.priority : 'medium',
        status: 'todo',
        needsOwnerApproval: t?.needsOwnerApproval !== false,
        sourceMeetingId: active.id,
        deliverableId: null,
        createdAt: todayShort(),
        updatedAt: todayShort()
      };
      state.tasks.push(task);
      createdTasks.push(task);
    });

    const archivedMeeting = {
      id: active.id,
      number: active.number,
      date: todayShort(),
      topic: String(parsed.topic || active.topic || `Meeting #${active.number}`).trim(),
      status: 'ended',
      summary: String(parsed.summary || '').trim(),
      decisions: Array.isArray(parsed.decisions) ? parsed.decisions.map(d => String(d).trim()).filter(Boolean) : [],
      createdTaskIds: createdTasks.map(t => t.id),
      transcript: transcript.slice()
    };
    state.meetings.push(archivedMeeting);

    const nextNum = archivedMeeting.number + 1;
    state.activeMeeting = {
      id: `MTG-${String(nextNum).padStart(3, '0')}`,
      number: nextNum,
      topic: 'Weekly Team Room',
      startedAt: nowISO(),
      transcript: []
    };

    state.bots.forEach(b => {
      b.status = 'idle';
      b.currentTaskId = null;
    });

    logActivity(
      state,
      'pm',
      `Meeting #${archivedMeeting.number} අවසන් → Memory ${addedMemories.length}ක් save කළා, අලුත් Tasks ${createdTasks.length}ක් Dashboard එකට දැම්මා.`
    );
    saveState(state);

    return {
      meeting: archivedMeeting,
      addedMemories,
      createdTasks
    };
  }

  async function executeTask(taskId, onProgress) {
    let state = loadState();
    const task = state.tasks.find(t => t.id === taskId);
    if (!task) throw new Error(`Task ${taskId} not found.`);
    const bot = getBot(state, task.assignee);

    // Mark working
    task.status = 'in_progress';
    task.updatedAt = todayShort();
    bot.status = 'working';
    bot.currentTaskId = task.id;
    logActivity(state, bot.id, `${bot.name} "${task.title}" (${task.id}) වැඩේ පටන් ගත්තා.`);
    saveState(state);
    if (onProgress) onProgress({ phase: 'working', task, bot });

    try {
      const codeHint = bot.id === 'developer' || /html|app|website|prototype|ui|page|wireframe/i.test(`${task.title} ${task.description}`)
        ? 'If this task asks for a web app, website, or UI prototype, include a complete, working, self-contained HTML+CSS+JS document inside a single ```html ... ``` code block (no paid APIs, mobile-first, Sinhala+English labels).'
        : 'Produce a crisp, practical, structured Markdown deliverable in clear Sinhala (with short English technical terms where useful), ready for Owner (CEO) approval.';

      const systemPrompt = [
        bot.systemPrompt,
        'You have LEFT the meeting room and are now executing your assigned company task autonomously.',
        'Respect ALL persistent company memory, Boss preferences, and the Rs. 0 rule.',
        codeHint,
        'End with a short "Owner Approval Check" (2 bullet points).'
      ].join('\n');

      const userPrompt = [
        buildMemoryContext(state),
        '',
        '=== ASSIGNED TASK ===',
        `ID: ${task.id}`,
        `Title: ${task.title}`,
        `Description: ${task.description}`,
        `Priority: ${task.priority}`,
        `Source Meeting: ${task.sourceMeetingId || 'Dashboard'}`
      ].join('\n');

      const output = await callAI(systemPrompt, userPrompt, {
        temperature: 0.5,
        onStatus: (msg) => {
          if (onProgress) onProgress({ phase: 'status', message: msg, task, bot });
        }
      });

      // Reload latest state to avoid overwriting concurrent edits
      state = loadState();
      const freshTask = state.tasks.find(t => t.id === taskId);
      const freshBot = getBot(state, bot.id);
      const hasHtml = /```html\s*[\s\S]*?```/i.test(output);
      const delivType = hasHtml ? 'html-prototype'
        : bot.id === 'researcher' ? 'spec'
          : bot.id === 'designer' ? 'design'
            : bot.id === 'qa' ? 'qa'
              : bot.id === 'developer' ? 'code'
                : 'plan';

      const deliv = {
        id: nextDeliverableId(state),
        taskId: freshTask.id,
        botId: freshBot.id,
        title: freshTask.title,
        type: delivType,
        content: output.trim(),
        createdAt: `${todayShort()} ${timeShort()}`,
        approved: false
      };
      state.deliverables.unshift(deliv);
      freshTask.deliverableId = deliv.id;
      freshTask.status = 'review';
      freshTask.needsOwnerApproval = true;
      freshTask.updatedAt = todayShort();
      freshBot.status = 'review_ready';
      freshBot.currentTaskId = null;

      // Remember completion in company memory
      state.memory.push({
        id: nextMemoryId(state),
        category: 'product',
        text: `${freshBot.name} ${freshTask.id} ("${freshTask.title}") වැඩේ ඉවර කරලා Owner Review එකට Deliverable ${deliv.id} දැම්මා.`,
        source: `Task ${freshTask.id}`,
        createdAt: todayShort()
      });
      logActivity(state, freshBot.id, `✅ ${freshBot.name} ${freshTask.id} ඉවර කළා → Deliverable ${deliv.id} Owner Approval එකට ready!`);
      saveState(state);
      if (onProgress) onProgress({ phase: 'done', task: freshTask, bot: freshBot, deliverable: deliv });
      return deliv;
    } catch (err) {
      state = loadState();
      const freshTask = state.tasks.find(t => t.id === taskId);
      const freshBot = getBot(state, bot.id);
      if (freshTask) freshTask.status = 'todo';
      if (freshBot) { freshBot.status = 'idle'; freshBot.currentTaskId = null; }
      logActivity(state, bot.id, `⚠ ${bot.name} ${taskId} run error: ${err.message}`);
      saveState(state);
      throw err;
    }
  }

  const GH_TOKEN_KEY = 'ms_dev_gh_token_v1';
  const GH_OWNER = 'mmpoddas';
  const GH_REPO = 'Company';

  function loadGitHubToken() {
    return (localStorage.getItem(GH_TOKEN_KEY) || '').trim();
  }

  function saveGitHubToken(token) {
    const clean = String(token || '').trim();
    if (clean) localStorage.setItem(GH_TOKEN_KEY, clean);
    else localStorage.removeItem(GH_TOKEN_KEY);
    notify('github');
    return clean;
  }

  function hasGitHubToken() {
    return Boolean(loadGitHubToken());
  }

  function slugifyTitle(text) {
    const s = String(text || '').toLowerCase()
      .replace(/[^a-z0-9]+/g, '-')
      .replace(/^-+|-+$/g, '')
      .slice(0, 36);
    return s || `app-${Date.now().toString(36).slice(-4)}`;
  }

  function ghHeaders(token) {
    const t = (token || loadGitHubToken()).trim();
    if (!t) throw new Error('NO_GH_TOKEN');
    return {
      'Accept': 'application/vnd.github+json',
      'Authorization': `Bearer ${t}`,
      'Content-Type': 'application/json',
      'X-GitHub-Api-Version': '2022-11-28'
    };
  }

  async function testGitHubBridge(token) {
    const res = await fetch(`https://api.github.com/repos/${GH_OWNER}/${GH_REPO}`, {
      headers: ghHeaders(token)
    });
    const data = await res.json().catch(() => ({}));
    if (!res.ok) throw new Error(data.message || `GitHub HTTP ${res.status}`);
    return {
      fullName: data.full_name,
      canPush: Boolean(data.permissions?.push),
      isPublic: !data.private
    };
  }

  async function createGitHubTaskIssue(title, bodyMarkdown) {
    const cleanTitle = title.startsWith('[AI Task]') ? title : `[AI Task] ${title}`;
    const res = await fetch(`https://api.github.com/repos/${GH_OWNER}/${GH_REPO}/issues`, {
      method: 'POST',
      headers: ghHeaders(),
      body: JSON.stringify({
        title: cleanTitle,
        body: bodyMarkdown,
        labels: ['ai-task']
      })
    });
    const data = await res.json().catch(() => ({}));
    if (!res.ok) throw new Error(data.message || `GitHub Issue HTTP ${res.status}`);
    const state = loadState();
    logActivity(state, 'devops', `🔗 Auto-queued GitHub Issue #${data.number} for Antigravity Subagents: "${cleanTitle}"`);
    saveState(state);
    return { number: data.number, url: data.html_url, title: data.title };
  }

  async function listGitHubTaskIssues() {
    const url = `https://api.github.com/repos/${GH_OWNER}/${GH_REPO}/issues?labels=ai-task&state=open&per_page=15`;
    const headers = hasGitHubToken() ? ghHeaders() : { 'Accept': 'application/vnd.github+json' };
    const res = await fetch(url, { headers });
    const data = await res.json().catch(() => []);
    if (!res.ok) throw new Error(data.message || `GitHub HTTP ${res.status}`);
    return (Array.isArray(data) ? data : [])
      .filter(it => !it.pull_request)
      .map(it => ({
        number: it.number,
        title: it.title,
        url: it.html_url,
        createdAt: String(it.created_at || '').slice(0, 10)
      }));
  }

  function toBase64Utf8(str) {
    const bytes = new TextEncoder().encode(str);
    let bin = '';
    for (let i = 0; i < bytes.length; i++) bin += String.fromCharCode(bytes[i]);
    return btoa(bin);
  }

  async function publishProductToGitHubPages(slugInput, htmlContent, commitMessage) {
    const slug = String(slugInput || '').trim().toLowerCase();
    if (!/^[a-z0-9][a-z0-9-]{1,40}$/.test(slug)) {
      throw new Error('Slug එක lowercase English letters, numbers, සහ "-" විතරක් වෙන්න ඕනෙ (උදා: my-cool-app).');
    }
    const cleanHtml = sanitizeHallucinatedUrls(String(htmlContent || '').trim());
    if (!cleanHtml || cleanHtml.length < 40) {
      throw new Error('Valid HTML content එකක් නැහැ.');
    }
    const path = `products/${slug}/index.html`;
    const apiUrl = `https://api.github.com/repos/${GH_OWNER}/${GH_REPO}/contents/${path}`;

    // Check if file already exists so we pass its sha for updates
    let existingSha = null;
    const getRes = await fetch(apiUrl, { headers: ghHeaders() });
    if (getRes.ok) {
      const existing = await getRes.json().catch(() => ({}));
      existingSha = existing.sha || null;
    } else if (getRes.status !== 404) {
      const errData = await getRes.json().catch(() => ({}));
      throw new Error(errData.message || `GitHub read HTTP ${getRes.status}`);
    }

    const body = {
      message: commitMessage || `Publish product: ${slug} (from MS Development Dashboard)`,
      content: toBase64Utf8(cleanHtml),
      branch: 'main'
    };
    if (existingSha) body.sha = existingSha;

    const putRes = await fetch(apiUrl, {
      method: 'PUT',
      headers: ghHeaders(),
      body: JSON.stringify(body)
    });
    const putData = await putRes.json().catch(() => ({}));
    if (!putRes.ok) throw new Error(putData.message || `GitHub publish HTTP ${putRes.status}`);

    const liveUrl = `https://mmpoddas.github.io/Company/products/${slug}/`;
    const state = loadState();
    state.memory.push({
      id: nextMemoryId(state),
      category: 'product',
      text: `Live Product published to ${liveUrl} (repo path: ${path}).`,
      source: 'GitHub Auto-Publish',
      createdAt: todayShort()
    });
    logActivity(state, 'devops', `🚀 Published live app → ${liveUrl} (Pages rebuild takes ~30s)`);
    saveState(state);
    return {
      slug,
      path,
      liveUrl,
      commitUrl: putData.commit?.html_url || `https://github.com/${GH_OWNER}/${GH_REPO}/blob/main/${path}`
    };
  }

  function buildGitHubIssueUrl(title, bodyMarkdown) {
    const t = encodeURIComponent(title.startsWith('[AI Task]') ? title : `[AI Task] ${title}`);
    const b = encodeURIComponent(bodyMarkdown);
    return `https://github.com/${GH_OWNER}/${GH_REPO}/issues/new?labels=ai-task&title=${t}&body=${b}`;
  }

  function extractHtmlBlock(markdown) {
    const m = /```html\s*([\s\S]*?)```/i.exec(String(markdown || ''));
    return m ? m[1].trim() : null;
  }

  function exportBackupJson() {
    const payload = {
      exportedAt: nowISO(),
      osState: loadState()
    };
    return JSON.stringify(payload, null, 2);
  }

  function importBackupJson(rawText) {
    const parsed = JSON.parse(rawText);
    const nextState = parsed.osState || parsed;
    if (!Array.isArray(nextState.bots) || !Array.isArray(nextState.tasks)) {
      throw new Error('Invalid MS Development backup file.');
    }
    saveState(nextState);
    return nextState;
  }

  function resetAll() {
    const fresh = defaultState();
    saveState(fresh);
    return fresh;
  }

  global.MSDevStore = {
    DEFAULT_MODELS,
    MODEL_FALLBACKS,
    loadBrain,
    saveBrain,
    hasBrain,
    loadGitHubToken,
    saveGitHubToken,
    hasGitHubToken,
    testGitHubBridge,
    createGitHubTaskIssue,
    listGitHubTaskIssues,
    publishProductToGitHubPages,
    slugifyTitle,
    loadState,
    saveState,
    applyRemoteState,
    subscribe,
    logActivity,
    getBot,
    nextTaskId,
    nextMemoryId,
    buildMemoryContext,
    callAI,
    extractJson,
    extractHtmlBlock,
    endMeetingAndSync,
    saveMeetingWithoutAI,
    executeTask,
    buildGitHubIssueUrl,
    exportBackupJson,
    importBackupJson,
    resetAll,
    sleep,
    todayShort,
    timeShort,
    uid
  };
})(window);
