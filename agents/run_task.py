#!/usr/bin/env python3
"""Run a single AI Lab task with its assigned bot and save output to deliverables/.

Usage:
  python3 agents/run_task.py T-002
"""

from __future__ import annotations

import datetime as dt
import sys
from pathlib import Path

from run_meeting import COMPANY_PATH, ROOT, TASKS_PATH, call_llm, load_json, save_json

DELIVERABLES_DIR = ROOT / "deliverables"


def main() -> int:
    if len(sys.argv) < 2:
        print("Usage: python3 agents/run_task.py <TASK_ID> (e.g. T-002)")
        return 1

    task_id = sys.argv[1].strip().upper()
    company = load_json(COMPANY_PATH)
    tasks_data = load_json(TASKS_PATH)

    task = next((t for t in tasks_data.get("tasks", []) if t["id"].upper() == task_id), None)
    if not task:
        print(f"Task '{task_id}' not found in tasks.json.")
        return 1

    bot = next((b for b in company["team"] if b["id"] == task["assignee"]), None)
    if not bot:
        print(f"Assignee bot '{task['assignee']}' not found in company.json.")
        return 1

    print(f"Assigning {task['id']} to {bot['name']} ({bot['role']})...", flush=True)
    system_prompt = (
        f"{bot['systemPrompt']}\n"
        "Deliver a crisp, structured, practical Markdown output in natural Sinhala "
        "(keep short English tech terms where helpful). Include a short 'Owner Approval Check' section at the end."
    )
    user_prompt = (
        f"Company: {company['name']}\n"
        f"Mission: {company['mission']}\n\n"
        f"Task ID: {task['id']}\n"
        f"Title: {task['title']}\n"
        f"Summary: {task.get('summary', '')}\n"
        f"Priority: {task.get('priority', 'medium')}\n\n"
        "Complete this task now so the Owner (CEO) can review and approve it."
    )
    output = call_llm(system_prompt, user_prompt, max_tokens=900)

    DELIVERABLES_DIR.mkdir(parents=True, exist_ok=True)
    out_path = DELIVERABLES_DIR / f"{task['id']}.md"
    header = (
        f"# {task['id']}: {task['title']}\n\n"
        f"- **Bot:** {bot['name']} ({bot['role']})\n"
        f"- **Date:** {dt.date.today().isoformat()}\n"
        f"- **Status:** Ready for Owner Review\n\n---\n\n"
    )
    out_path.write_text(header + output + "\n", encoding="utf-8")

    task["status"] = "review"
    tasks_data["updatedAt"] = dt.date.today().isoformat()
    save_json(TASKS_PATH, tasks_data)

    print(f"Saved deliverable to {out_path} and moved {task['id']} to 'review'.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
