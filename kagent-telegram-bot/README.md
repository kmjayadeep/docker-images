# kagent-telegram-bot

Telegram front end and Alertmanager webhook for a kagent agent, talking to it over A2A.

| Env | Meaning |
| --- | --- |
| `TELEGRAM_BOT_TOKEN` | BotFather token (from a Secret) |
| `TELEGRAM_CHAT_ID` | Comma-separated allowed chat ids; the first one receives alert posts |
| `KAGENT_A2A_URL` | e.g. `http://kagent-controller.kagent.svc.cluster.local:8083/api/a2a/kagent/homelab-sre/` |
| `ALERT_DEDUP_SECONDS` | One investigation per Alertmanager group key per window (default 3600). A repeat notification whose alerts all started before the window is never investigated, even after a restart |
| `A2A_TIMEOUT_SECONDS` | Agent call timeout (default 600) |
| `MAX_CONCURRENT_INVESTIGATIONS` | Default 2 |
| `LISTEN_PORT` | HTTP port for `/alertmanager`, `/flux`, `/task` and `/healthz` (default 8080) |
| `FLUX_VERIFY_DELAY_SECONDS` | Wait before investigating a Flux failure, so transient errors can heal (default 120) |
| `FLUX_DEDUP_SECONDS` | One Flux investigation per namespace per window (default 600) |
| `FLUX_REPEAT_SECONDS` | The same Flux failure (same objects and messages, commit ids ignored) is investigated again only after this long (default 86400) |
| `FLUX_FORGET_SECONDS` | A namespace with no Flux event for this long counts as healed; its next failure is new (default 3600) |
| `ALERT_REPEAT_NOTIFY_SECONDS` | Alertmanager repeats of a firing group with no new alert are posted at most once per window (default 86400); new alerts and resolves are always posted |
| `AGENT_ERROR_NOTIFY_SECONDS` | Failed agent runs from alerts, Flux and `/task` (model down, provider out of credit) are posted once per window and counted, the rest only logged (default 3600). Chat answers are always sent |
| `TASK_QUIET_PATTERN` | `/task` answers fully matching this case-insensitive regex are logged, not posted (default `\W*nothing new\W*`) |
| `FLUX_POST_OK` | Also post answers that start with `OK`, meaning the failure healed before the agent looked (default `false`: logged only) |
| `GITHUB_APP_ID`, `GITHUB_APP_INSTALLATION_ID`, `GITHUB_APP_PRIVATE_KEY` | Enable the merge policy (same Secret as the GitHub MCP server) |
| `GITHUB_REPOS` | Comma-separated `owner/repo` list the merge policy watches |
| `AUTOMERGE_UPDATE_TYPES` | Renovate update types the bot may merge on its own (default `patch,digest,pin,pinDigest`) |
| `AUTOMERGE_BLOCK_LABELS` | Labels that always require the operator (default `critical-infra`) |
| `SQUASH_MERGE_REPOS` | Subset of `GITHUB_REPOS` merged with squash instead of a merge commit (rulesets that require linear history) |
| `DEPLOY_ON_MERGE_REPOS` | Subset of `GITHUB_REPOS` where a merge to the default branch deploys at once through a GitHub Actions run: never merged automatically, no merge while a run on the base branch is unfinished, and the runs of the merge commit are followed and their result posted. Needs the App's Actions read permission; without it the merge still works and the bot says the run cannot be read |
| `DEPLOY_WATCH_TIMEOUT_SECONDS` | How long a deploy run is followed before the bot reports it as still running (default 1800) |
| `MERGE_POLICY_INTERVAL_SECONDS` | Policy pass interval (default 1800); a pass also runs after every gitops `/task` and on `/prs` |
| `MUSIC_MCP_URL` | music-mcp base URL (for example `http://music-mcp.kagent.svc.cluster.local:8000`); enables `/music` and the 👍/👎/⬇ buttons under a digest. Unset disables both |
| `MUSIC_AGENT` | Agent for `/music` and whose `/task` answers get digest buttons (default `music-curator`) |
| `MOVIE_MCP_URL` | movie-mcp base URL; enables `/movie` and the 👍/👎/⬇ buttons under a movie digest (title button opens TMDB). Unset disables both |
| `MOVIE_AGENT` | Agent for `/movie` and whose `/task` answers get movie digest buttons (default `movie-curator`) |
| `QOBUZ_STORE` | Qobuz store whose search the digest title buttons open (default `ch-fr`; empty makes them plain labels) |
| `GPU_PORTAL_URL` | In-cluster gpu-portal URL (for example `http://gpu-portal.gpu-portal.svc.cluster.local:8080`); enables `/gpu`. Unset disables it |
| `GPU_WATCH_SECONDS`, `GPU_POLL_SECONDS` | How long and how often the `/gpu` message follows a switch (defaults 900 and 15) |

Alertmanager receiver: `webhook_configs: [{url: http://<service>:8080/alertmanager, send_resolved: true}]`.
Flux events: route `alertname =~ "^Flux"` (from the notification-controller `alertmanager` Provider) to `webhook_configs: [{url: http://<service>:8080/flux, send_resolved: false}]`; the Flux Alert should send error events only (`eventSeverity: error`); the bot asks the agent to investigate the failing namespace.
Scheduled tasks: `POST /task` with `{"agent": "<name in the same kagent namespace>", "prompt": "...", "title": "..."}`; the answer is posted to the alert chat. The `/task` endpoint takes `KAGENT_A2A_URL` with the agent segment replaced, so every agent in the namespace is reachable.
Unauthorized chats get a reply containing their chat id and nothing else.

Merge policy: a Renovate PR is merged by the bot only when every update type in its body table is in `AUTOMERGE_UPDATE_TYPES`, it carries none of `AUTOMERGE_BLOCK_LABELS`, at least one check run exists on its head and all are green, `mergeable_state` is `clean`, and a comment from the bot's own GitHub App containing `<!-- kagent-renovate-review -->` says `Verdict: merge`. Every other PR that carries such a review comment (Renovate PRs everywhere, any author in repositories whose scheduled review covers all PRs) and every `kagent/*` PR whose checks are green or absent (docs-only) is posted once per head SHA with Merge and Skip buttons; a PR whose head is a fork is posted without buttons and cannot be merged by the bot; the decision is recorded as a PR comment (`<!-- kagent-merge-asked sha=… -->`, `<!-- kagent-merge-skipped sha=… -->`), so a restart never asks twice. The merge happens on the button press from an allow-listed chat, after re-checking the PR. `/prs` runs a pass on demand.

Chat: the bot registers its commands with Telegram on start (`setMyCommands`, scoped to the allowed chats), so they appear in the `/` menu. `/home`, `/money`, `/music` and `/movie` switch the chat to that agent: later plain messages go there until `/sre` switches back (the mode lives in memory and resets to `homelab-sre` on restart). Sent without a question, a switch command posts quick-question buttons (`q:<prefix>:<n>` callbacks). `/help` shows the current agent; `/new` forgets all sessions. Agent answers are rendered from Markdown to Telegram HTML (`md_to_html`), with a plain-text resend if Telegram rejects the markup. Replying to a bot message sends the reply, with the quoted message, to the agent whose emoji starts it (🏠 💰 🎵 🎬), otherwise to `homelab-sre`.

GPU switch: `/gpu` reads the portal's `GET /api/state` and posts what runs on the B60 with a button per catalog entry (`g:<id>`; `g:` refreshes). A press sends `POST /api/switch {"config": "<id>"}` with `Origin` set to `GPU_PORTAL_URL` (the portal compares it with `Host`), then edits the message every `GPU_POLL_SECONDS` until the entry is ready or failed. Switching away from a ready or starting `Games` entry (Wolf) first asks for a confirming press (`G:<id>`), quoting the entry's `stops` text. No model is involved; the portal's own NetworkPolicy must admit the bot.
