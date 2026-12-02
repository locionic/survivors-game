"""Reusable closed-loop AI Game Dev workflow for locionic/survivors-game.

Phases:
1. Audit & Design: Inspect current build, screenshots, sprite sheets, and scripts
   to pick top concrete improvements for the requested focus area.
2. Build: Implement each improvement sequentially (with headless tests).
3. Verify & Visual Gate: Run ./scripts/dev_verify.sh and visually inspect
   qa_montage.jpg / combat_crop.png; retry fix once if QA fails.
4. Ship (when auto_deploy=True): Reset .godot/uid_cache.bin, commit, push to
   origin/master, and deploy via ./scripts/deploy_itch.sh.
"""

focus = str(args.get("focus", "animations")).strip() or "animations"
max_tasks = int(args.get("max_tasks", 2))
auto_deploy = bool(args.get("auto_deploy", True))

REPO_CONTEXT = """
Repository: /workspaces/thy/survivors-game (Godot 4.3 WebGL2 Compatibility game: Z-Survivor).
Key rules:
- Never print or leak secrets from .env or .env.local.
- Never run audit_sprite_cohesion.py --apply with a low threshold (< 0.62) on walk sheets.
- Preserve existing comments/docstrings unrelated to your edits.
- Keep temporary debug images out of git (delete them or keep them in tools/ai_dev/out/ untracked).
- Always run `git checkout -- .godot/uid_cache.bin` after Godot --import or export commands.
""".strip()

phase("1. Audit & Design")
log(f"Starting AI Game Dev cycle | focus={focus} | max_tasks={max_tasks} | auto_deploy={auto_deploy}")

critic = agent(
    f"""You are the Lead Game Designer & Animation Director for Z-Survivor (Godot 4.3).
{REPO_CONTEXT}
Inspect the codebase, sprite sheets under assets/textures/custom/, scripts (player.gd, zombie.gd, arena.gd, ui/hud.gd), and latest QA outputs in tools/ai_dev/out/ (qa_montage.jpg, combat_crop.png).
Focus area: {focus}""",
    role="Animation & Gameplay Critic",
)

plan = await critic(
    f"""Audit the project specifically for '{focus}' and return a focused plan of at most {max_tasks} high-impact, concrete, non-overlapping improvements we can implement and verify right now.

Check both:
1. 64x64 sprite sheets (head/outfit consistency across down/right/left/up, frame-to-frame cohesion/jitter across F0..F3 for heroes AND zombies, FPS).
2. Procedural Godot 4 motion & combat feel in scripts/player.gd and scripts/zombie.gd (idle breathing, attack/melee lunge & swing, hit squash/knockback, zombie attack telegraph, death fall/fade, weapon recoil/muzzle feedback).

For each task, provide:
- title (short imperative)
- files (exact paths)
- spec (clear implementation instructions and acceptance criteria)
- test_hint (what to assert in tests/verify_game.gd or check visually)""",
    schema={
        "type": "object",
        "properties": {
            "summary": {"type": "string"},
            "tasks": {
                "type": "array",
                "items": {
                    "type": "object",
                    "properties": {
                        "title": {"type": "string"},
                        "files": {"type": "array", "items": {"type": "string"}},
                        "spec": {"type": "string"},
                        "test_hint": {"type": "string"},
                    },
                    "required": ["title", "files", "spec", "test_hint"],
                },
            },
        },
        "required": ["summary", "tasks"],
    },
)

tasks = plan.get("tasks", [])[:max_tasks]
log(f"Critic summary: {plan.get('summary', '')}")
for idx, t in enumerate(tasks, 1):
    log(f"Task {idx}: {t['title']} -> {', '.join(t['files'])}")

phase("2. Implement")

async def implement_task(task: dict) -> dict:
    return await agent(
        f"""You are a Senior Godot 4 Gameplay & Pixel-Art Engineer.
{REPO_CONTEXT}

Implement this improvement cleanly and completely:
Title: {task['title']}
Target files: {', '.join(task['files'])}
Specification:
{task['spec']}

Verification / Test hint:
{task['test_hint']}

Requirements:
- Read only the relevant sections of the target files before editing.
- If modifying sprite sheets with Python/PIL or gen_sheet_2x2.py, visually inspect the updated frames with read_file to confirm zero artifacts, and clean up any temporary debug PNGs before finishing.
- If editing GDScript, add or update a concise headless assertion in tests/verify_game.gd when appropriate, and run `./scripts/ci.sh` to confirm all headless checks pass.
- Do NOT commit or push; leave clean working tree edits for QA Gatekeeper.""",
        schema={
            "type": "object",
            "properties": {
                "title": {"type": "string"},
                "changed_files": {"type": "array", "items": {"type": "string"}},
                "notes": {"type": "string"},
                "ci_passed": {"type": "boolean"},
            },
            "required": ["title", "changed_files", "notes", "ci_passed"],
        },
        role=f"Implement: {task['title'][:36]}",
    )

impl_results = await pipeline(tasks, implement_task)
for res in impl_results:
    log(f"Implemented '{res['title']}' (ci_passed={res['ci_passed']}): {res['notes']}")

phase("3. Verify & Visual Gate")

async def run_qa_gate(attempt: int) -> dict:
    return await agent(
        f"""You are the QA Gatekeeper for Z-Survivor.
{REPO_CONTEXT}

Run `./scripts/dev_verify.sh` and wait for it to complete.
Then visually inspect:
- tools/ai_dev/out/qa_montage.jpg
- tools/ai_dev/out/combat_crop.png
- tools/ai_dev/out/lobby.png

Check that:
1. `./scripts/dev_verify.sh` exits 0 (`=== ALL Z-SURVIVOR CHECKS PASSED ===` and `[qa_visual] Browser checks passed`).
2. Sprites, animations, lighting, and HUD look clean with no regressions or visual artifacts.

If anything fails, describe the exact failure and files to fix.""",
        schema={
            "type": "object",
            "properties": {
                "passed": {"type": "boolean"},
                "exit_code": {"type": "integer"},
                "telemetry": {"type": "string"},
                "visual_notes": {"type": "string"},
                "failure_reason": {"type": "string"},
            },
            "required": ["passed", "exit_code", "visual_notes"],
        },
        role=f"QA Gate #{attempt}",
    )

qa = await run_qa_gate(1)
log(f"QA Gate #1: passed={qa['passed']} exit={qa['exit_code']} | {qa['visual_notes']}")

if not qa["passed"]:
    phase("3b. Auto-Fix & Re-Verify")
    fix_res = await agent(
        f"""You are a Senior Godot 4 Engineer fixing a QA failure.
{REPO_CONTEXT}

QA Gate #1 failed with:
{qa.get('failure_reason', '')}
Visual notes: {qa.get('visual_notes', '')}

Diagnose and fix the issue, verify with `./scripts/ci.sh`, and leave clean working-tree edits.""",
        schema={"type": "string"},
        role="QA Failure Fixer",
    )
    log(f"Fixer result: {fix_res}")
    qa = await run_qa_gate(2)
    log(f"QA Gate #2: passed={qa['passed']} exit={qa['exit_code']} | {qa['visual_notes']}")

if not qa["passed"]:
    raise RuntimeError(f"QA Gate failed after retry: {qa.get('failure_reason', qa['visual_notes'])}")

if auto_deploy:
    phase("4. Commit, Push & Deploy")
    ship = await agent(
        f"""You are the Release Engineer for Z-Survivor.
{REPO_CONTEXT}

QA Gate passed. Now:
1. Run `git checkout -- .godot/uid_cache.bin && git status -sb`.
2. Ensure no temporary debug images are staged; stage only the intended source/asset changes.
3. Commit with a clear conventional commit message for focus '{focus}'.
4. Push to origin/master using `.env` GITHUB_TOKEN:
   `set -a && . ./.env && set +a && GIT_TERMINAL_PROMPT=0 git -c credential.helper= -c credential.helper='!f() {{ echo "username=x-access-token"; echo "password=${{GITHUB_TOKEN}}"; }}; f' push origin HEAD`
5. Deploy to itch.io:
   `set -a && . ./.env && set +a && ./scripts/deploy_itch.sh`
6. Run `git checkout -- .godot/uid_cache.bin && git status -sb` and report the commit SHA and itch.io build/version.""",
        schema={
            "type": "object",
            "properties": {
                "commit_sha": {"type": "string"},
                "itch_build": {"type": "string"},
                "clean_tree": {"type": "boolean"},
            },
            "required": ["commit_sha", "itch_build", "clean_tree"],
        },
        role="Release & Deploy",
    )
    log(f"Shipped commit {ship['commit_sha']} | itch.io: {ship['itch_build']} | clean={ship['clean_tree']}")
