# MoonBit hackathon acceptance materials

Entry point for reviewers of the December 2026 MoonBit online open
source hackathon entry. All numbers below are measured locally with
`moon` 0.1.20261207 on 2026-12-21; reproduce with the commands
shown.

## What this is

`cn_amount` — a MoonBit-native library to parse, format and
cross-check Chinese financial uppercase amounts （人民币大写金额）,
the form in which bid documents and contracts restate the total
price. Exact integer-cents arithmetic, typed errors with positions,
strict/compatible grammar modes. See `docs/FINANCIAL_RULES.md`.

## Origin and what is new (not a simple port)

Upstream: the `amounts` module of
[TenderGuard-CN](https://github.com/arcstanx-dot/tenderguard-cn)
(MIT, offline bid-document compliance checker; local baseline
commit `fa29380`), whose Python parser returns yuan as `float`.

| Capability | Upstream Python | This package | Kind |
| --- | --- | --- | --- |
| Uppercase → amount parsing | float yuan, `None` on error | integer cents, sequence validation | port + rework |
| Cents → canonical uppercase formatting | — | full formatter, zero rules across 亿/万 | new |
| Arabic-numeral amount parsing | — | strict, no silent rounding, pre-checked overflow | new |
| Numeric vs uppercase cross-check | — | `Match`/`Mismatch(diff)`/invalid-side distinction | new |
| Typed errors with positions | — | `AmountError` enum (11 variants) | new |
| Strict vs compatible grammar modes | single lenient mode | formal-grammar strict mode | new |
| Normalize to canonical form | — | parse + re-format, idempotent | new |
| Overflow / negative policy | implicit (float) | explicit range cap, typed errors | new |
| Property verification | unit cases | 250,000 fixed-seed iterations per test run | new |
| Cross-language differential test | — | 10,000 shared cases vs upstream | new |
| Multi-backend verification | n/a | wasm, wasm-gc, js, native all green | new |

## Verification evidence (measured 2026-12-21)

```bash
moon fmt            # formatted
moon check --deny-warn   # 0 errors, 0 warnings
moon test --deny-warn    # 32 tests, all pass (~4 s)
moon test --target wasm / wasm-gc / js / native   # 32/32 each
moon run cmd/main        # demo cross-checks
```

- Directed data rows: **669** (`tools/generate_tests.py`, fixed
  seed; expected uppercase strings from an independent Python
  formatter): 566 format/strict-parse/compatible-parse rows,
  numeric valid/invalid rows, invalid-grammar rows for both modes.
- Property iterations per run: **250,000** — 100,000 consecutive
  cents round-trips, 100,000 fixed-seed random full-range
  round-trips, 50,000 mutated amounts all rejected; normalize
  idempotence sampled on top.
- Differential test vs upstream Python (`tools/differential_test.py`,
  10,000 shared cases: valid amounts, mutations, token soup,
  prefix/spacing variants): **9,227 agreement rows** embedded as a
  regression test and passing. The remaining **773** cases fall in
  one known-by-design divergence class: the upstream regex rejects
  the canonical `元零Y分` form (e.g. `零元零伍分`) that this library
  accepts; they are excluded from the embedded rows and documented
  here rather than silently dropped. No other divergence class was
  found.

## Acceptance checklist status

Done: library + demo + CI (multi-backend), MIT license with
upstream attribution, bilingual README, financial-rules doc,
directed/property/differential tests, typed API.

Pending (entrant actions, not code): public GitHub repository
push, hackathon signup form, community group nickname =
GitHub ID, MoonBit365 login, Mooncakes publish
(`moon register`/`moon login` + `moon publish`) and fresh-project
install verification, demo recording. Mooncakes package name will
be `arcstanx-dot/cn_amount` (module name in `moon.mod`).

## Known limitations

- Range capped below 10^12 yuan (no `兆` unit); negative amounts
  rejected. Both are explicit typed errors, documented in
  `docs/FINANCIAL_RULES.md`.
- Error positions in compatible mode refer to the
  whitespace-stripped text.
