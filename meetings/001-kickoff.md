# Meeting #001 — AI Lab Kickoff: අපේ පළමු mini software project එක සහ සතිපතා වැඩ කරන විදිහ

- **Date:** 2026-12-31
- **Company:** MS Development
- **Mode:** Starter Kickoff Session (Prepared by Antigravity)
- **Owner:** Owner (CEO)

> **සටහන:** Environment එකේ තියෙන `OPENAI_API_KEY` එක `401 Invalid API key` ලබා දුන් නිසා මේ පළමු kickoff meeting එක starter session එකක් විදිහට මෙහි සකස් කර ඇත. ඉදිරි Weekly Meetings කෙලින්ම මේ Antigravity chat එකෙන් හෝ valid API key එකක් දැමූ පසු `agents/run_meeting.py` එකෙන් run කරන්න පුළුවන්.

## 🗣️ Team Discussion

### නිමාලි (Nimali) — *Project Manager Bot*
ආයුබෝවන් හැමෝටම! MS Development එකේ පළමු Weekly Meeting එකට සාදරයෙන් පිළිගන්නවා. අපේ Owner කිව්වේ එයා අලුතෙන්ම පටන් ගන්න නිසා සරල, ලස්සන, ඉක්මනින් අත්හදා බලන්න පුළුවන් පළමු mini project එකක් තෝරගන්න කියලා. කවිඳු, මුලින්ම අපිට සතියකින් හදලා test කරන්න පුළුවන් හොඳ ideas ටිකක් කියන්න.

### කවිඳු (Kavindu) — *Product Researcher Bot*
මම beginner-friendly, ඇත්තටම එදිනෙදා ප්‍රයෝජනවත් ideas 3ක් ගෙනාවා:
1) **Daily Expense & Budget Tracker (සිංහලෙන්)** — දවසේ වියදම් ඉක්මනින් ලියාගෙන මාසේ ඉතුරු වෙන ගාන බලන සරල web app එකක්.
2) **Smart Study / Habit Tracker** — දිනපතා පුරුදු සහ ඉලක්ක tick කරන, streak එක පෙන්නන app එකක්.
3) **Small Business Quote / Invoice Generator** — පොඩි ව්‍යාපාර වලට ලස්සන bill/invoice PDF එකක් තත්පර 30න් හදාගන්න tool එකක්.
මගේ vote එක **#1 (Expense Tracker)** හෝ **#3 (Invoice Generator)** — දෙකම ලංකාවේ අයටත් තේරෙනවා, ඉක්මනින් MVP එක හදන්නත් පුළුවන්.

### සිතුමි (Sithumi) — *UI/UX Designer Bot*
මමත් #1 (Expense Tracker) එකට කැමතියි! පළමු version එකට screens 2ක් තිබ්බම ඇති — (1) අද වියදම add කරන සරල button එකක් සහ form එකක්, (2) මේ මාසේ මුළු වියදම සහ category අනුව පොඩි chart එකක්. Phone එකෙන් පාවිච්චි කරන අය වැඩි නිසා mobile-first, ලස්සන dark/light theme support තියෙන clean UI එකක් මම design කරන්නම්.

### රොෂාන් (Roshan) — *Software Developer Bot*
තාක්ෂණික පැත්තෙන් බැලුවම, පළමු experiment එකට අපි server/database වලින් සංකීර්ණ කරන්න ඕනේ නැහැ. Single-page web app එකක් (HTML/CSS/JS + browser `localStorage`) විදිහට හැදුවොත් දවස් 2-3කින් working prototype එකක් Owner ට දෙන්න පුළුවන්, hosting වියදමත් 0යි! පස්සේ Owner කැමති නම් accounts සහ cloud sync එකතු කරමු.

### තරිඳු (Tharindu) — *QA & Security Tester Bot*
හොඳ plan එකක්! මම build එක ආවම මේ දේවල් 4 check කරන්නම්: (1) Phone screen එකේ button හරියට click වෙනවද, (2) Page එක refresh කළත් data නැති වෙන්නේ නැද්ද, (3) වැරදි ඉලක්කම්/හිස් fields දැම්මම crash වෙන්නේ නැද්ද, (4) Sinhala + English වචන ලස්සනට පේනවද. අවදානමක් නැතුව Owner ට review කරන්න දෙන්න පුළුවන්.

## ✅ Key Decisions (ප්‍රධාන තීරණ)
- MS Development එකේ වැඩ කටයුතු සරල weekly cycle එකකට ගෙන යාම: Meeting → Design → Build → QA → Owner Approval.
- පළමු mini project එක සඳහා hosting වියදම් නැති, mobile-friendly prototype එකක් (single-page web app) සෑදීම.
- කවිඳු යෝජනා කළ ideas 3න් (Expense Tracker, Habit Tracker, Invoice Generator) Owner කැමති එක තේරීමට ඉදිරිපත් කිරීම.

## 📋 Next Week Action Items (ඊළඟ සතියේ වැඩ)
- **researcher**: පළමු mini project idea 3 සංසන්දනය කර shortlist එක Owner ට යවන්න *(Owner Approval අවශ්‍යයි)*
- **designer**: තෝරාගන්නා project එකට screens 2ක wireframe එකක් සැලසුම් කරන්න *(Owner Approval අවශ්‍යයි)*
- **developer**: No-cost prototype template එක සකස් කරන්න
- **qa**: Mini-app QA checklist එක සකස් කරන්න

## 🙋 Questions for Owner (CEO)
- කවිඳුගේ ideas 3න් (1. Expense Tracker, 2. Habit Tracker, 3. Invoice Generator) පළමු project එක විදිහට කෝකද හදන්නේ?
- සතියේ කවදාද, කීයටද අපේ Weekly AI Meeting එක auto run කරන්න කැමති? (උදා: ඉරිදා රෑ 8:00)
