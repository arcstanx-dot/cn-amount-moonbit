# Financial amount rules implemented by cn_amount

This document states exactly which forms the library accepts, which
it rejects, and why. Everything below is covered by tests
(`moon test`); nothing here is aspirational.

## Representation and range

- Amounts are exact integer cents （分） in an `Int64`. No float ever
  touches an amount (the legacy `parse_cn_amount_yuan -> Double?`
  helper exists only for display convenience).
- Supported range: **0 ≤ amount < 10^12 yuan** (one trillion yuan,
  `10^14` cents). There is no `兆` unit; amounts at or above the cap
  are rejected with `AmountError::Overflow`, detected before any
  multiplication that could wrap `Int64`.
- Negative amounts are rejected with
  `AmountError::NegativeNotSupported` (formal bid/contract amounts
  are non-negative; accounting reversals are out of scope).
- `cents_to_numeric_string` / `format_decimal` are exact for every
  `Int64` cents value, including `Int64::MIN`.

## Uppercase grammar

Integer part: sections of up to four digits joined by `亿` then
`万`, small units `仟佰拾` in descending order inside a section,
each unit at most once per section, big units at most once and in
descending order. A digit may not directly follow a non-zero digit.

Fraction part after `元`, canonical forms:

| Form | Meaning | Example |
| --- | --- | --- |
| `元整` | no fraction | 壹佰元整 = 100.00 |
| `元X角整` | X ≠ 0 | 壹元伍角整 = 1.50 |
| `元零Y分` | Y ≠ 0 | 壹元零伍分 = 1.05 |
| `元X角Y分` | X, Y ≠ 0 | 壹万贰仟元伍角叁分 = 12000.53 |

Zero rules: `零` marks skipped positions inside/across sections
（壹佰零壹元， 壹亿零壹元， 壹万零壹拾元）. The formatter emits exactly
one `零` for a run of skipped positions and never a trailing `零`
before `元` (except the amount `零元整` itself).

### Strict mode (`ParseMode::Strict`)

Formal financial text only:

- formal digits `零壹贰叁肆伍陆柒捌玖` and formal units `拾佰仟万亿`
  (common `一二两十百千` rejected);
- `元` is mandatory; fraction must be one of the canonical forms
  above (`壹佰元叁分` without `零` is rejected; `整` never
  accompanies `分`; `X角` without `整`/`分` is rejected);
- a digit is required before every unit (`拾万元整` rejected,
  write `壹拾万元整`);
- no doubled `零`, no `零` before a small/big unit, no trailing
  `零` before `元` (except `零元整`);
- no whitespace inside the amount (leading/trailing is trimmed);
- optional `人民币` prefix; suffix is `整` only (`正` rejected).

### Compatible mode (`ParseMode::Compatible`)

Everything strict accepts, plus the variants found in real
documents and in the upstream TenderGuard-CN parser:

- common digits/units (`一二两三…`, `十百千`), `〇`;
- whitespace anywhere, optional `元`, optional `整`/`正` suffix
  (possibly repeated);
- implicit one before a unit (`拾万元整` = 100,000 yuan);
- non-canonical fractions (`壹佰元叁分`, `壹佰元伍角`,
  `壹佰元伍角零分`).

Neither mode silently corrects an illegal amount: malformed input
is an error, never a guessed value.

## Rejected in both modes (examples)

`万万`, `壹壹万`, `拾佰`, `壹佰佰元整` (duplicate unit),
`壹拾贰拾元整`, `壹万亿元整` (unit order), `壹元整伍分`,
`壹元伍角伍角`, `壹佰元ABC`, `壹佰元元整`, `万元整`,
`负壹佰元整`, empty input, amounts ≥ 10^12 yuan.

Typed errors (`AmountError`) distinguish these cases and carry the
0-based character position: `DuplicateUnit(2)` for `壹佰佰元整`,
`MissingDigits(0)` for strict `拾万元整`, and so on. Positions count
characters of the trimmed input (compatible mode: after internal
whitespace removal), including a `人民币` prefix.

## Numeric grammar

`parse_decimal`: optional `人民币`/`¥`/`￥` prefix, optional `元`
suffix, digits with optional thousands separators (`,`/`，`, each
must be followed by a digit), optional fraction of one or two
decimal digits (`.`/`．`). More than two decimals is an error,
never a silent rounding. Scientific notation (`1e8`), `NaN`,
`Infinity`, a leading `+`, and bare `.5`/`100.` are rejected.
Overflow is pre-checked before each multiply-add.

## Cross-check semantics

`cross_check(numeric, uppercase)` returns `Match`,
`Mismatch(diff_cents)` where `diff = uppercase - numeric`, or
`InvalidNumeric`/`InvalidUppercase` with the typed error. A
one-cent disagreement is a mismatch, not a parse failure — the
distinction bid reviewers need.
