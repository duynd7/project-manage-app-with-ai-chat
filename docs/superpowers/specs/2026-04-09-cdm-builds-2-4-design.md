# CDM Builds 2-4 Design Spec

**Date:** 2026-04-09
**Project:** CDM
**Team:** DuyND7 (dev), TienNM5 (dev), LichND (dev), QuynhTMD (QC)

## Context

Build 1 (Gameplay) completes Apr 15. This spec covers the next 3 builds, scheduled to run in parallel where possible to maximize team utilization.

## Build 2: Bảng xếp hạng (Leaderboard)

**Scope:** Single leaderboard table, sorted by score/wins. No tiers, no seasons.

| Task | Owner | Start | Finish | Duration |
|------|-------|-------|--------|----------|
| BXH Client | DuyND7 | Apr 15 | Apr 15 | 1d |
| BXH Server | TienNM5 | Apr 15 | Apr 15 | 1d |
| Test BXH | QuynhTMD | Apr 16 | Apr 16 | 1d |
| **Milestone: Build 2** | — | **Apr 17** | — | 0d |

## Build 3: Settings & Cam Nang + Social Login

### Settings & Cam Nang
**Scope:**
- **Settings:** Sound toggle, language selection
- **Cam Nang:** UI screen displaying game rules (read-only reference)

### Social Login
**Scope:** Add Google/Facebook/Apple login options to existing login flow. Does not replace current login. No account linking.

| Task | Owner | Start | Finish | Duration |
|------|-------|-------|--------|----------|
| Settings & Cam Nang | DuyND7 | Apr 16 | Apr 17 | 2d |
| Social Login Client | DuyND7 | Apr 18 | Apr 18 | 1d |
| Social Login Server | TienNM5 | Apr 16 | Apr 16 | 1d |
| Test Settings + Social Login | QuynhTMD | Apr 24 | Apr 24 | 1d |
| **Milestone: Build 3** | — | **Apr 25** | — | 0d |

## Build 4: Tutorial

**Scope:** Interactive tutorial — a practice match against a bot. Triggered on first play. Player learns gameplay mechanics by actually playing.

| Task | Owner | Start | Finish | Duration |
|------|-------|-------|--------|----------|
| Tutorial Dev | LichND | Apr 15 | Apr 18 | 4d |
| Test Tutorial round 1 | QuynhTMD | Apr 21 | Apr 21 | 1d |
| Fix bug Tutorial | LichND | Apr 22 | Apr 22 | 1d |
| Test Tutorial round 2 | QuynhTMD | Apr 23 | Apr 23 | 1d |
| **Milestone: Build 4** | — | **Apr 24** | — | 0d |

## Resource Schedule (Apr 15 - Apr 25)

| Date | DuyND7 | TienNM5 | LichND | QuynhTMD |
|------|--------|---------|--------|----------|
| Apr 15 Tue | BXH Client | BXH Server | Tutorial | — |
| Apr 16 Wed | Settings | Social Login Server | Tutorial | Test BXH |
| Apr 17 Thu | Settings | — | Tutorial | — |
| Apr 18 Fri | Social Login Client | — | Tutorial | — |
| Apr 21 Mon | — | — | — | Test Tutorial r1 |
| Apr 22 Tue | — | — | Fix bug Tutorial | — |
| Apr 23 Wed | — | — | — | Test Tutorial r2 |
| Apr 24 Thu | — | — | — | Test Settings+SL |
| Apr 25 Fri | — | — | — | — |

## Dependencies

- All builds are **independent** — no cross-build dependencies
- Leaderboard does NOT require Social Login
- Test phases require corresponding dev tasks to be complete
- Tutorial fix bug requires test round 1 to be complete
- Tutorial test round 2 requires fix bug to be complete

## Scheduling Approach

Maximize parallelism: all dev tracks start Apr 15 simultaneously. QuynhTMD tests each build as it completes rather than waiting for all builds to finish.
