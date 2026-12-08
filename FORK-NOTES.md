# Fork notes (andrewsederholm/sure)

This is a personal fork of [we-promise/sure](https://github.com/we-promise/sure). Upstream's
`AGENTS.md` / `CLAUDE.md` / `docs/llm-guides/` still apply. This file only covers what is
different about the fork. It's kept separate so upstream syncs don't conflict.

## Ground rules

- **Ask before acting.** Propose a plan and get the owner's OK before code changes, commits,
  pushes, new dependencies or installing tools. Reading and investigating is always fine.
- **This repo is public.** Never commit secrets, hostnames or IP addresses.
- `origin` = this fork, `upstream` = we-promise/sure.

## Fork-only changes

- **Cash-flow Calendar** (issue #1, PR #2): a Calendar page with daily income/spending
  (transfers included, pending marked), a Bills layer you can toggle, and a drawer that opens
  when you click a day. Possible follow-ups the owner mentioned: paycheck chips and projected
  totals for future days.
- When syncing from upstream, watch these files the fork touches:
  `app/views/layouts/application.html.erb` (calendar nav item) and `config/routes.rb`
  (calendar routes).

## Image pipeline

- `.github/workflows/fork-image.yml` runs `ci.yml`, then pushes
  `ghcr.io/andrewsederholm/sure` (amd64; tags `latest`, `main`, `sha-<sha>`) on every push to
  `main`. The owner's production instance runs this image.
- Only `fork-image`, `ci` and `pr` workflows are enabled; the other upstream workflows were
  disabled with `gh workflow disable`. If an upstream sync adds a new workflow, decide whether
  to disable it.

## Dev environment gotchas

- Ruby and Node versions come from the repo; the previous setup used mise. If `ruby` isn't
  found, add the mise shims to `PATH`.
- Postgres needs `max_locks_per_transaction=512` and `max_connections=300`. Without them, the
  parallel test workers fail with "out of shared memory".
- Keep `.env.test` **minimal**: `TZ=UTC` plus DB credentials. Copying `.env.test.example` breaks
  tests (blank `FOO =` lines load as `""` instead of unset; any value for
  `SIMPLEFIN_INCLUDE_PENDING` disables pending). Tests assume UTC like CI.
- With that in place, the baseline was fully green (≈18.4k runs) with rubocop, biome and
  brakeman clean.
