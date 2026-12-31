# MS Development 🚀 (Rs. 0 Product Company)

සතයක්වත් වියදම් නොකර (**Rs. 0 / Free Stack**) AI Bots ලාගේ කණ්ඩායමක් සමඟ **අපේම Apps සහ Websites** හදලා launch කරන සොෆ්ට්වෙයාර් කම්පනිය!

**ඔයා තමයි Owner (CEO)** — අවසාන තීරණ සහ approval දෙන්නේ ඔයා. අනිත් හැම වැඩක්ම කරන්නේ AI Bots ලා 5 දෙනා.

👉 සම්පූර්ණ **Rs. 0 Free Game Plan** එක බලන්න: [`FREE_STACK.md`](FREE_STACK.md)

## ඔයාගේ AI Team එක
| Bot නම | Role එක | වගකීම |
|---|---|---|
| **නිමාලි (Nimali)** | Project Manager Bot | Weekly meeting මෙහෙයවීම, tasks බලන එක, summary දීම |
| **කවිඳු (Kavindu)** | Product Researcher Bot | අලුත් app / website ideas ගෙන ඒම |
| **සිතුමි (Sithumi)** | UI/UX Designer Bot | ලස්සන, සරල, mobile-friendly screens plan කිරීම |
| **රොෂාන් (Roshan)** | Software Developer Bot | Rs. 0 Apps, websites, සහ code හැදීම |
| **තරිඳු (Tharindu)** | QA & Security Tester Bot | Bugs, අඩුපාඩු, සහ risks check කිරීම |

## Folder Structure එක
- `company.json` — කම්පනියේ නම, Rs. 0 budget policy, සහ Bots ලා 5 දෙනාගේ instructions.
- `FREE_STACK.md` — Bot කෙනෙක්වත් සල්ලි දීලා ගන්නේ නැතුව වැඩ කරන **Rs. 0 Game Plan** එක.
- `tasks.json` — සියලුම වැඩ (To Do / In Progress / Review / Done) තියෙන task board එක.
- `boardroom/index.html` — **Live Voice Boardroom (Rs. 0)!** Boss වොයිස් එකෙන් කතා කරන්න, Bots 5 දෙනාම වෙන වෙනම වොයිස් එකෙන් උත්තර දෙයි (Web Speech API — Chrome on phone/PC).
- `products/` — අපේම Apps සහ Websites! (GitHub Pages වලින් Rs. 0 ට live කරන්න පුළුවන්)
- `meetings/` — සතිපතා පවත්වන AI Meetings වල transcripts සහ decisions.
- `deliverables/` — Bots ලා වැඩ කරලා හදන documents / plans / checklists.
- `agents/run_meeting.py` — Optional: Free-tier OpenAI-compatible API key එකකින් standalone run කරන script එක.
- `agents/run_task.py` — Optional: Task එකක් Bot කෙනෙක්ට දෙන script එක.

## 🎤 Voice Boardroom එක run කරන විදිහ (Meetings වලදී කතා කරන්න!)
- **GitHub Pages (Rs. 0) හරහා** `boardroom/index.html` Chrome එකෙන් open කරන්න → **🎤 කතා කරන්න (Boss Voice)** ඔබලා සිංහලෙන් හෝ English වලින් කතා කරන්න!
- Meeting එක ඉවර වුණාම දකුණු පැත්තේ **Antigravity / GitHub Handoff** summary එක copy කරලා Antigravity chat එකේ paste කරන්න → software එක build කරලා GitHub එකට push කරන්න පුළුවන්.
- අනිත් වෙලාවට `tasks.json` සහ chat messages පාවිච්චි කරලා වැඩ බලාගන්න.

## සල්ලි නැතුව Weekly Meeting එක run කරන විදිහ (Rs. 0)
1. **ලේසිම විදිහ (API Key ඕනේ නැහැ!):** Antigravity chat එකේ **"මේ සතියේ AI meeting එක තියන්න"** කියලා කියන්න — නැත්නම් `/schedule` පාවිච්චි කරලා සෑම ඉරිදාම රෑ 8:00ට (`Asia/Colombo`) auto run කරන්න!
2. **Optional Standalone Script:** Free-tier key එකක් (Google AI Studio / Groq / OpenRouter) දැමූ පසු:
   ```bash
   python3 agents/run_meeting.py --add-tasks
   ```
3. **Offline Preview:**
   ```bash
   python3 agents/run_meeting.py --dry-run
   ```
