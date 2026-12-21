# cn_amount — Chinese Financial Uppercase Amounts in MoonBit

[![CI](https://github.com/arcstanx-dot/cn-amount-moonbit/actions/workflows/ci.yml/badge.svg)](https://github.com/arcstanx-dot/cn-amount-moonbit/actions/workflows/ci.yml)

Parse, format and cross-check Chinese financial uppercase amounts
(人民币大写金额, e.g. `壹佰零陆万肆仟陆佰元整`) in pure MoonBit.

Bid documents and contracts state the total price twice: in Arabic
numerals and in Chinese financial uppercase characters. When the two
disagree, Chinese procurement rules generally treat the uppercase
amount as authoritative, so a mismatch must be caught before
submission. This library does that check — and the conversions around
it — with exact integer-cents arithmetic (no floats).

## Features

- **Parse** uppercase amounts to integer cents, with sequence
  validation that rejects malformed input (`万万`, `壹壹万`, `拾佰`)
  instead of producing garbage values. Formal digits (壹贰叁) and
  common digits (一二三), `万`/`亿` sections, `角`/`分` fractions,
  optional `人民币` prefix and `整` suffix.
- **Format** integer cents back to the canonical uppercase form,
  with correct zero handling across `亿`/`万` sections.
  `parse ∘ format` is the identity (round-trip property in tests).
- **Parse** Arabic-numeral amounts (`1,064,600.00`, `¥580000`,
  `12000.5元`) strictly: more than two decimals is an error, never a
  silent rounding.
- **Cross-check** the two forms: `amounts_text_match("1,064,600.00",
  "壹佰零陆万肆仟陆佰元整") == true`.
- **Typed errors**: `parse_uppercase("壹佰佰元整", Strict)` is
  `Err(DuplicateUnit(2))`, not a bare `None`. Strict mode enforces
  the formal financial grammar; compatible mode accepts common
  variants. `cross_check` distinguishes a one-cent mismatch
  (`Mismatch(1000)` = uppercase 10.00 yuan higher) from a parse
  failure on either side. Rules: `docs/FINANCIAL_RULES.md`.

Supported range: 0 to just under one trillion yuan (no `兆` unit).

## Usage

```moonbit
let cents = @cn_amount.parse_cn_amount_cents("壹万贰仟元伍角叁分")
// Some(1200053)  -- 12,000.53 yuan

let text = @cn_amount.format_cn_amount_cents(118000000L)
// Some("壹佰壹拾捌万元整")

let ok = @cn_amount.amounts_text_match(
  "1,064,600.00",
  "壹佰零陆万肆仟陆佰元整",
)
// true
```

## Run the demo and tests

Requires the [MoonBit toolchain](https://www.moonbitlang.com/download).

```bash
moon run cmd/main        # runnable example
moon test                # 33 test cases (see below)
moon check --deny-warn   # type check, zero warnings
```

Demo output:

```text
1,064,600.00  vs  壹佰零陆万肆仟陆佰元整  ->  MATCH 一致
12000.53  vs  壹万贰仟元伍角叁分  ->  MATCH 一致
580000  vs  伍拾捌万元整  ->  MATCH 一致
1064601.00  vs  壹佰零陆万肆仟陆佰元整  ->  MISMATCH 不一致
118000000 cents -> 壹佰壹拾捌万元整
人民币壹佰壹拾捌万元整 -> 1180000.00 yuan
```

## API

| Function | Description |
| --- | --- |
| `parse_cn_amount_cents(String) -> Int64?` | Uppercase amount → cents |
| `parse_cn_amount_yuan(String) -> Double?` | Uppercase amount → yuan |
| `format_cn_amount_cents(Int64) -> String?` | Cents → canonical uppercase |
| `parse_numeric_amount_cents(String) -> Int64?` | Arabic-numeral amount → cents |
| `amounts_match(Int64, String) -> Bool` | Cents vs uppercase text |
| `amounts_text_match(String, String) -> Bool` | Numeric text vs uppercase text |
| `cents_to_numeric_string(Int64) -> String` | Cents → `"12000.53"` |
| `parse_uppercase(String, ParseMode) -> Result[Amount, AmountError]` | Uppercase → amount, typed errors |
| `parse_decimal(String) -> Result[Amount, AmountError]` | Numeric → amount, overflow pre-checked |
| `format_uppercase(Amount) -> Result[String, AmountError]` | Amount → canonical uppercase |
| `format_decimal(Amount) -> String` | Amount → `"12000.53"` |
| `cross_check(String, String) -> ValidationResult` | Match / Mismatch(diff) / invalid side |
| `normalize_uppercase(String) -> Result[String, AmountError]` | Canonicalize compatible input |
| `validate_uppercase(String, ParseMode) -> Result[Unit, AmountError]` | Grammar check only |

## Verification

Measured 2026-12-21 with moon 0.1.20261207: 33 test cases, all
passing on the wasm, wasm-gc, js and native backends. The suite
includes 669 directed data rows (expected strings from an
independent Python formatter), 250,000 fixed-seed property
iterations per run (round-trips + mutation rejection), and 9,227
differential rows against the TenderGuard-CN Python upstream out
of 10,000 shared cases (the rest are one documented divergence
class: upstream rejects the canonical `元零Y分` form). Details and
reproduction commands: `docs/HACKATHON.md`. Usage guide
(Chinese): `docs/USAGE.md`; runnable bid-check example:
`moon run examples/bid_check`.

## 中文说明

标书与合同的总价通常写两遍：阿拉伯数字一遍，中文大写金额一遍。
两处不一致时，按政府采购惯例以大写金额为准，提交前必须核对。
本库用整数「分」做精确计算，提供大写金额解析（带畸形输入校验）、
数字转大写格式化、阿拉伯数字金额严格解析，以及大小写一致性校验。
支持范围为 0 至一万亿元以下。

## Origin

The uppercase parser is a MoonBit port of the `amounts` module of
[TenderGuard-CN](https://github.com/arcstanx-dot/tenderguard-cn)
(MIT), an offline bid-document compliance checker; its original
Python test cases are ported in `cn_amount_test.mbt`. The formatter,
the numeric-amount parser, the consistency checks and the round-trip
tests are new in this package, written for the MoonBit online open
source hackathon (December 2026 season).

## License

MIT
