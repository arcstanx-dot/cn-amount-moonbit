# Changelog

## Unreleased

- `AmountError::message()` and `ValidationResult::message()`:
  human-readable Chinese explanations (1-based character positions,
  signed mismatch difference in yuan) for UI/log display.
- Runnable example `examples/bid_check` (bid/contract amount
  cross-check end to end) and Chinese usage guide `docs/USAGE.md`.
- Tests: 33 test cases (new message coverage).

## 0.2.0 — 2026-12-21

- Typed API layer (`amount_strict.mbt`): `Amount` (integer cents),
  `AmountError` with character positions, `ParseMode::Strict` /
  `Compatible`, `ValidationResult` distinguishing mismatch from
  parse failure.
- `parse_uppercase`, `parse_decimal` (overflow pre-checked before
  each multiply-add), `format_uppercase`, `format_decimal`,
  `cross_check`, `normalize_uppercase`, `validate_uppercase`.
- Strict financial grammar: formal digits/units only, mandatory
  `元`, canonical `角/分/整` forms, no implicit digit, zero-placement
  rules.
- Fixes: numeric parser no longer accepts a trailing thousands
  separator (`100,`); `cents_to_numeric_string` exact at
  `Int64::MIN`.
- Tests: 32 test cases — 669 directed data rows, 250,000
  fixed-seed property iterations, 9,227 differential rows against
  the TenderGuard-CN Python upstream; verified on wasm, wasm-gc,
  js and native backends; `moon check --deny-warn` clean.
- Docs: `docs/FINANCIAL_RULES.md`, `docs/HACKATHON.md`.

## 0.1.0 — 2026-12-21

- Initial release: uppercase amount parser ported from
  TenderGuard-CN (integer cents, sequence validation), canonical
  formatter, strict Arabic-numeral parser, consistency checks,
  runnable demo, CI.
