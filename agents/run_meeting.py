#!/usr/bin/env python3
"""Weekly AI Boardroom Meeting Runner for MS Development.

Zero external dependencies: uses Python standard library only.
Reads OPENAI_API_KEY, OPENAI_BASE_URL, and OPENAI_MODEL from environment variables.
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import os
import re
import sys
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parent.parent
COMPANY_PATH = ROOT / "company.json"
TASKS_PATH = ROOT / "tasks.json"
MEETINGS_DIR = ROOT / "meetings"


def load_json(path: Path) -> dict[str, Any]:
    with path.open("r", encoding="utf-8") as f:
        return json.load(f)


def save_json(path: Path, data: dict[str, Any]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
        f.write("\n")


def chat_endpoint(base_url: str) -> str:
    cleaned = base_url.rstrip("/")
    if cleaned.endswith("/chat/completions"):
        return cleaned
    return f"{cleaned}/chat/completions"


def call_llm(system_prompt: str, user_prompt: str, max_tokens: int = 450) -> str:
    api_key = os.environ.get("OPENAI_API_KEY", "").strip()
    base_url = os.environ.get("OPENAI_BASE_URL", "https://api.openai.com/v1").strip()
    model = os.environ.get("OPENAI_MODEL", "gpt-4o-mini").strip()

    if not api_key:
        raise RuntimeError(
            "OPENAI_API_KEY is not set. "
            "Rs. 0 options: (1) Run weekly meetings directly inside Antigravity chat with no API key, "
            "(2) use a free-tier OpenAI-compatible key (Google AI Studio / Groq / OpenRouter), or "
            "(3) pass --dry-run to preview."
        )

    payload = {
        "model": model,
        "messages": [
            {"role": "system", "content": system_prompt},
            {"role": "user", "content": user_prompt},
        ],
        "temperature": 0.7,
        "max_tokens": max_tokens,
    }
    req = urllib.request.Request(
        chat_endpoint(base_url),
        data=json.dumps(payload).encode("utf-8"),
        headers={
            "Content-Type": "application/json",
            "Accept": "application/json",
            "Authorization": f"Bearer {api_key}",
            "User-Agent": "MSDevelopment/1.0",
        },
        method="POST",
    )
    try:
        with urllib.request.urlopen(req, timeout=90) as resp:
            body = json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as exc:
        detail = exc.read().decode("utf-8", errors="replace")[:400]
        if exc.code == 401:
            raise RuntimeError(
                f"AI API HTTP 401 (Invalid API key): {detail}\n"
                "Tip (Rs. 0): Set a free-tier key from Google AI Studio / Groq / OpenRouter, "
                "or run weekly meetings directly in Antigravity chat (no key needed)."
            ) from exc
        raise RuntimeError(f"AI API HTTP {exc.code}: {detail}") from exc
    except urllib.error.URLError as exc:
        raise RuntimeError(f"AI API connection error: {exc.reason}") from exc

    choices = body.get("choices") or []
    if not choices:
        raise RuntimeError("AI API returned no choices.")
    message = choices[0].get("message") or {}
    content = (message.get("content") or "").strip()
    if not content:
        raise RuntimeError("AI API returned an empty response.")
    return content


def next_meeting_number() -> int:
    MEETINGS_DIR.mkdir(parents=True, exist_ok=True)
    max_num = 0
    for path in MEETINGS_DIR.glob("*.json"):
        match = re.match(r"^(\d+)-", path.name)
        if match:
            max_num = max(max_num, int(match.group(1)))
    return max_num + 1


def format_transcript_so_far(entries: list[dict[str, str]]) -> str:
    if not entries:
        return "(තවම කිසිවෙක් කතා කර නැත.)"
    return "\n\n".join(f"**{e['name']} ({e['role']}):** {e['message']}" for e in entries)


def format_tasks_brief(tasks_data: dict[str, Any]) -> str:
    lines = []
    for t in tasks_data.get("tasks", []):
        flag = " [Owner Approval]" if t.get("needsOwnerApproval") else ""
        lines.append(f"- {t['id']} [{t['status']}] ({t['assignee']}): {t['title']}{flag}")
    return "\n".join(lines) if lines else "(තවම tasks නැත.)"


def make_slug(text: str) -> str:
    ascii_only = re.sub(r"[^a-zA-Z0-9]+", "-", text).strip("-").lower()
    return ascii_only[:32] or "weekly-meeting"


def extract_json_block(raw: str) -> dict[str, Any]:
    fenced = re.search(r"```(?:json)?\s*(\{.*?\})\s*```", raw, re.DOTALL)
    candidate = fenced.group(1) if fenced else raw
    brace_start = candidate.find("{")
    brace_end = candidate.rfind("}")
    if brace_start != -1 and brace_end != -1 and brace_end > brace_start:
        candidate = candidate[brace_start : brace_end + 1]
    return json.loads(candidate)


def render_markdown(meeting: dict[str, Any]) -> str:
    lines = [
        f"# Meeting #{meeting['number']:03d} — {meeting['topic']}",
        "",
        f"- **Date:** {meeting['date']}",
        f"- **Company:** {meeting['company']}",
        f"- **Mode:** {meeting['mode']}",
        f"- **Owner:** {meeting['owner']}",
        "",
        "## 🗣️ Team Discussion",
        "",
    ]
    for entry in meeting["transcript"]:
        lines.append(f"### {entry['name']} — *{entry['role']}*")
        lines.append(entry["message"])
        lines.append("")

    lines.append("## ✅ Key Decisions (ප්‍රධාන තීරණ)")
    for item in meeting.get("decisions", []):
        lines.append(f"- {item}")
    lines.append("")

    lines.append("## 📋 Next Week Action Items (ඊළඟ සතියේ වැඩ)")
    for task in meeting.get("actionItems", []):
        approval = " *(Owner Approval අවශ්‍යයි)*" if task.get("needsOwnerApproval") else ""
        lines.append(f"- **{task.get('assignee', 'pm')}**: {task.get('title', '')}{approval}")
    lines.append("")

    lines.append("## 🙋 Questions for Owner (CEO)")
    for q in meeting.get("ownerQuestions", []):
        lines.append(f"- {q}")
    lines.append("")
    return "\n".join(lines)


def run_dry(company: dict[str, Any], topic: str, number: int, slug: str) -> dict[str, Any]:
    today = dt.date.today().isoformat()
    transcript = []
    for member in company["team"]:
        transcript.append(
            {
                "botId": member["id"],
                "name": member["name"],
                "role": member["role"],
                "message": (
                    f"[Dry Run] '{topic}' ගැන {member['role']} විදිහට මගේ මූලික යෝජනාව මෙතන සටහන් වෙනවා. "
                    f"Real mode එකේදී API එක හරහා සැබෑ AI සාකච්ඡාවක් මෙහි පළ වේ."
                ),
            }
        )
    return {
        "number": number,
        "slug": slug,
        "date": today,
        "company": company["name"],
        "mode": "dry-run",
        "owner": company["owner"],
        "topic": topic,
        "transcript": transcript,
        "decisions": ["Dry-run mode එක සාර්ථකව ක්‍රියා කළා."],
        "actionItems": [
            {
                "title": "Real AI meeting එක run කරන්න",
                "assignee": "pm",
                "priority": "high",
                "needsOwnerApproval": False,
                "summary": "OPENAI_API_KEY env var සකසා run_meeting.py run කරන්න.",
            }
        ],
        "ownerQuestions": ["මේ dry-run test එක හොඳයිද? Real meeting එකක් පටන් ගමුද?"],
    }


def run_live(
    company: dict[str, Any],
    tasks_data: dict[str, Any],
    topic: str,
    owner_note: str,
    number: int,
    slug: str,
) -> dict[str, Any]:
    today = dt.date.today().isoformat()
    rules = "\n".join(f"- {r}" for r in company.get("ownerRules", []))
    tasks_brief = format_tasks_brief(tasks_data)
    transcript: list[dict[str, str]] = []

    print(f"Starting Weekly AI Meeting #{number:03d}: {topic}\n", flush=True)
    for idx, member in enumerate(company["team"], start=1):
        print(f"  [{idx}/{len(company['team'])}] {member['name']} speaking...", flush=True)
        system_prompt = (
            f"{member['systemPrompt']}\n\n"
            f"Company rules:\n{rules}\n"
            "Keep your reply concise (3-5 short sentences or bullet points), practical, friendly, "
            "and in natural Sinhala (use English only for short tech terms like MVP, UI, GitHub, AI)."
        )
        user_prompt = (
            f"Weekly Meeting #{number:03d}\n"
            f"Date: {today}\n"
            f"Topic: {topic}\n"
            f"Owner note: {owner_note or '(විශේෂ සටහනක් නැත — ඔබේ best judgment එකෙන් යෝජනා දෙන්න)'}\n\n"
            f"Current Task Board:\n{tasks_brief}\n\n"
            f"Conversation so far in this meeting:\n{format_transcript_so_far(transcript)}\n\n"
            f"Now give your short, clear contribution as {member['name']} ({member['role']}). "
            "Build on what previous teammates said instead of repeating them. "
            "Do NOT start your response with your own name header."
        )
        reply = call_llm(system_prompt, user_prompt, max_tokens=450)
        transcript.append(
            {
                "botId": member["id"],
                "name": member["name"],
                "role": member["role"],
                "message": reply,
            }
        )

    print("  [Summary] නිමාලි (Nimali) compiling decisions & Owner questions...", flush=True)
    pm = company["team"][0]
    summary_system = (
        f"{pm['systemPrompt']}\n"
        "Respond with ONLY valid JSON (no extra commentary) matching this exact schema:\n"
        "{\n"
        '  "decisions": ["string in Sinhala", ...],\n'
        '  "actionItems": [\n'
        '    {"title": "short Sinhala task", "assignee": "pm|researcher|designer|developer|qa", '
        '"priority": "high|medium|low", "needsOwnerApproval": true|false, "summary": "1 sentence Sinhala"}\n'
        "  ],\n"
        '  "ownerQuestions": ["clear short question for the Owner in Sinhala", ...]\n'
        "}"
    )
    summary_user = (
        f"Topic: {topic}\n"
        f"Full Meeting Transcript:\n{format_transcript_so_far(transcript)}\n\n"
        "Summarize into 2-4 decisions, 3-5 concrete action items (max 1 per bot), and 2 short questions "
        "for the Owner (CEO) to answer next."
    )
    raw_summary = call_llm(summary_system, summary_user, max_tokens=700)
    try:
        parsed = extract_json_block(raw_summary)
    except json.JSONDecodeError:
        parsed = {
            "decisions": ["Meeting transcript එක සාර්ථකව සුරකින ලදී; Owner review එක සඳහා සූදානම්."],
            "actionItems": [],
            "ownerQuestions": ["Transcript එක කියවලා මේ සතියේ ප්‍රමුඛතාවය (priority) approve කරනවද?"],
        }

    return {
        "number": number,
        "slug": slug,
        "date": today,
        "company": company["name"],
        "mode": "live",
        "model": os.environ.get("OPENAI_MODEL", ""),
        "owner": company["owner"],
        "topic": topic,
        "ownerNote": owner_note,
        "transcript": transcript,
        "decisions": parsed.get("decisions", []),
        "actionItems": parsed.get("actionItems", []),
        "ownerQuestions": parsed.get("ownerQuestions", []),
    }


def append_new_tasks(tasks_data: dict[str, Any], action_items: list[dict[str, Any]]) -> list[str]:
    existing = tasks_data.setdefault("tasks", [])
    max_id = 0
    for t in existing:
        m = re.match(r"^T-(\d+)$", str(t.get("id", "")))
        if m:
            max_id = max(max_id, int(m.group(1)))

    added: list[str] = []
    valid_bots = {"pm", "researcher", "designer", "developer", "qa"}
    for item in action_items:
        title = (item.get("title") or "").strip()
        if not title:
            continue
        max_id += 1
        task_id = f"T-{max_id:03d}"
        assignee = item.get("assignee", "pm")
        if assignee not in valid_bots:
            assignee = "pm"
        existing.append(
            {
                "id": task_id,
                "title": title,
                "assignee": assignee,
                "status": "todo",
                "priority": item.get("priority", "medium")
                if item.get("priority") in {"high", "medium", "low"}
                else "medium",
                "needsOwnerApproval": bool(item.get("needsOwnerApproval", False)),
                "summary": (item.get("summary") or "").strip(),
            }
        )
        added.append(task_id)
    if added:
        tasks_data["updatedAt"] = dt.date.today().isoformat()
        save_json(TASKS_PATH, tasks_data)
    return added


def main() -> int:
    parser = argparse.ArgumentParser(description="Run a weekly AI team meeting for MS Development.")
    parser.add_argument(
        "--topic",
        default="AI Lab Kickoff: අපේ පළමු mini software project එක සහ සතිපතා වැඩ කරන විදිහ",
        help="Meeting topic (Sinhala or English).",
    )
    parser.add_argument(
        "--slug",
        default="",
        help="Optional filename slug (ASCII).",
    )
    parser.add_argument(
        "--owner-note",
        default="",
        help="Optional instructions from the Owner (CEO) for this meeting.",
    )
    parser.add_argument(
        "--add-tasks",
        action="store_true",
        help="Append generated action items into tasks.json (only in live mode).",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Generate a sample meeting file without calling the AI API.",
    )
    args = parser.parse_args()

    company = load_json(COMPANY_PATH)
    tasks_data = load_json(TASKS_PATH)
    number = next_meeting_number()
    slug = make_slug(args.slug or args.topic)

    if args.dry_run:
        meeting = run_dry(company, args.topic, number, slug)
    else:
        meeting = run_live(company, tasks_data, args.topic, args.owner_note, number, slug)
        if args.add_tasks:
            added = append_new_tasks(tasks_data, meeting.get("actionItems", []))
            meeting["addedTaskIds"] = added
            if added:
                print(f"\nAdded tasks to tasks.json: {', '.join(added)}")

    stem = f"{number:03d}-{slug}"
    json_path = MEETINGS_DIR / f"{stem}.json"
    md_path = MEETINGS_DIR / f"{stem}.md"
    save_json(json_path, meeting)
    md_path.write_text(render_markdown(meeting), encoding="utf-8")

    print(f"\nSaved meeting minutes:\n  - {md_path}\n  - {json_path}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
