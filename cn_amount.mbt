/// Chinese financial uppercase amount (人民币大写金额) parsing,
/// formatting and consistency checking.
///
/// Bid documents and contracts state the total price twice: in Arabic
/// numerals and in Chinese financial uppercase characters (壹佰万…元整).
/// When the two disagree, Chinese procurement rules generally treat the
/// uppercase amount as authoritative, so a mismatch must be caught
/// before submission.
///
/// All amounts are handled as integer cents (分) to avoid float error.
///
/// The parser is a MoonBit port of the `amounts` module of
/// TenderGuard-CN (https://github.com/arcstanx-dot/tenderguard-cn,
/// MIT). The formatter, the numeric-amount parser and the consistency
/// checks are new in this package.

// ---------------------------------------------------------------------
// Character tables
// ---------------------------------------------------------------------

///|
/// Value of a digit character, or `None` if `c` is not a digit.
/// Accepts formal financial digits (壹贰叁…) and common digits (一二三…).
fn digit_value(c : Char) -> Int32? {
  match c {
    '零' | '〇' => Some(0)
    '壹' | '一' => Some(1)
    '贰' | '二' | '两' => Some(2)
    '叁' | '三' => Some(3)
    '肆' | '四' => Some(4)
    '伍' | '五' => Some(5)
    '陆' | '六' => Some(6)
    '柒' | '七' => Some(7)
    '捌' | '八' => Some(8)
    '玖' | '九' => Some(9)
    _ => None
  }
}

///|
/// Digit allowed in the 角/分 fraction part. Mirrors the original
/// Python implementation: 两 and 〇 are not accepted there.
fn frac_digit_value(c : Char) -> Int32? {
  match c {
    '两' | '〇' => None
    _ => digit_value(c)
  }
}

///|
/// Small unit (拾佰仟) value, or `None`.
fn small_unit_value(c : Char) -> Int32? {
  match c {
    '拾' | '十' => Some(10)
    '佰' | '百' => Some(100)
    '仟' | '千' => Some(1000)
    _ => None
  }
}

///|
/// Big unit (万亿) value, or `None`.
fn big_unit_value(c : Char) -> Int64? {
  match c {
    '万' => Some(10000L)
    '亿' => Some(100000000L)
    _ => None
  }
}

///|
fn is_space(c : Char) -> Bool {
  c == ' ' || c == '\t' || c == '\n' || c == '\r' || c == '　'
}

///|
/// Drop all whitespace (including the full-width space U+3000).
fn strip_spaces(s : String) -> String {
  let buf = StringBuilder()
  for c in s {
    if !is_space(c) {
      buf.write_char(c)
    }
  }
  buf.to_string()
}

///|
fn chars_of(s : String) -> Array[Char] {
  let out : Array[Char] = []
  for c in s {
    out.push(c)
  }
  out
}

// ---------------------------------------------------------------------
// Parsing: Chinese uppercase amount -> cents
// ---------------------------------------------------------------------

///|
/// Parse a Chinese financial uppercase amount into integer cents.
///
/// Examples:
/// - `"壹佰零陆万肆仟陆佰元整"` -> `Some(106460000L)` (1,064,600.00 yuan)
/// - `"壹万贰仟元伍角叁分"` -> `Some(1200053L)` (12,000.53 yuan)
/// - `"人民币壹佰壹拾捌万元整"` -> `Some(118000000L)`
/// - malformed input (`"万万"`, `"壹壹万"`, `"拾佰"`, `""`) -> `None`
///
/// Accepted forms: optional `人民币` prefix, optional `元` with an
/// optional `X角` / `Y分` / `零Y分` fraction, optional `整`/`正`
/// suffix, whitespace anywhere. Sequence validation rejects malformed
/// amounts (repeated big units, ascending small units, doubled
/// non-zero digits) instead of producing garbage values.
pub fn parse_cn_amount_cents(input : String) -> Int64? {
  let mut s = strip_spaces(input)
  if s.has_prefix("人民币") {
    s = s[3:].to_owned()
  }
  // Strip a trailing 整/正 (possibly repeated, as in the original).
  while s.has_suffix("整") || s.has_suffix("正") {
    s = s[:s.length() - 1].to_owned()
  }
  let chars = chars_of(s)
  let n = chars.length()
  if n == 0 {
    return None
  }
  // Fraction part: 元 (X角)? (Y分)?  |  元 零 Y分  |  元
  let mut frac_cents : Int64 = 0L
  let mut int_end = n
  // Find the last 元; the fraction, if any, follows it.
  let mut yuan_at = -1
  for i = 0; i < n; i = i + 1 {
    if chars[i] == '元' {
      yuan_at = i
    }
  }
  if yuan_at >= 0 {
    let rest = n - yuan_at - 1
    if rest == 0 {
      int_end = yuan_at
    } else if rest == 2 && chars[n - 1] == '角' {
      match frac_digit_value(chars[n - 2]) {
        Some(d) => frac_cents = d.to_int64() * 10L
        None => return None
      }
      int_end = yuan_at
    } else if rest == 2 && chars[n - 1] == '分' {
      match frac_digit_value(chars[n - 2]) {
        Some(d) => frac_cents = d.to_int64()
        None => return None
      }
      int_end = yuan_at
    } else if rest == 3 && chars[yuan_at + 1] == '零' && chars[n - 1] == '分' {
      match frac_digit_value(chars[n - 2]) {
        Some(d) => frac_cents = d.to_int64()
        None => return None
      }
      int_end = yuan_at
    } else if rest == 4 && chars[yuan_at + 2] == '角' && chars[n - 1] == '分' {
      match
        (frac_digit_value(chars[yuan_at + 1]), frac_digit_value(chars[n - 2])) {
        (Some(jiao), Some(fen)) =>
          frac_cents = jiao.to_int64() * 10L + fen.to_int64()
        _ => return None
      }
      int_end = yuan_at
    } else {
      return None
    }
  }
  if int_end == 0 {
    return None
  }
  // Integer part with sequence validation (ported from TenderGuard-CN).
  let mut total : Int64 = 0L
  let mut section : Int64 = 0L
  let mut number : Int32? = None
  let mut prev_digit : Int32? = None
  let mut last_small : Int32? = None
  let mut last_big : Int64? = None
  for i = 0; i < int_end; i = i + 1 {
    let c = chars[i]
    match digit_value(c) {
      Some(d) => {
        match prev_digit {
          Some(p) if p != 0 => return None
          _ => ()
        }
        number = Some(d)
        prev_digit = Some(d)
      }
      None =>
        match small_unit_value(c) {
          Some(unit) => {
            match last_small {
              Some(last) if unit >= last => return None
              _ => ()
            }
            last_small = Some(unit)
            let digit = match number {
              Some(d) => d
              None => 1
            }
            section = section + digit.to_int64() * unit.to_int64()
            number = None
            prev_digit = None
          }
          None =>
            match big_unit_value(c) {
              Some(unit) => {
                match last_big {
                  Some(last) if unit >= last => return None
                  _ => ()
                }
                let pending = match number {
                  Some(d) => d.to_int64()
                  None => 0L
                }
                if section == 0L && pending == 0L {
                  return None
                }
                last_big = Some(unit)
                last_small = None
                section = section + pending
                total = total + section * unit
                section = 0L
                number = None
                prev_digit = None
              }
              None => return None
            }
        }
    }
  }
  let tail = match number {
    Some(d) => d.to_int64()
    None => 0L
  }
  let yuan = total + section + tail
  // Supported range: below one trillion yuan (no 兆 unit).
  if yuan >= 1000000000000L {
    return None
  }
  Some(yuan * 100L + frac_cents)
}

///|
/// Parse a Chinese uppercase amount into yuan as a `Double`.
/// Prefer `parse_cn_amount_cents` for exact work.
pub fn parse_cn_amount_yuan(input : String) -> Double? {
  match parse_cn_amount_cents(input) {
    Some(cents) => Some(cents.to_double() / 100.0)
    None => None
  }
}

// ---------------------------------------------------------------------
// Formatting: cents -> Chinese uppercase amount
// ---------------------------------------------------------------------

///|
fn formal_digit(d : Int32) -> Char {
  match d {
    0 => '零'
    1 => '壹'
    2 => '贰'
    3 => '叁'
    4 => '肆'
    5 => '伍'
    6 => '陆'
    7 => '柒'
    8 => '捌'
    _ => '玖'
  }
}

///|
/// Append one 4-digit section (1..9999) without its big unit.
fn write_section(buf : StringBuilder, section : Int64) -> Unit {
  let units : Array[Char] = ['仟', '佰', '拾']
  let divisors : Array[Int64] = [1000L, 100L, 10L]
  let mut rest = section
  let mut zero_pending = false
  let mut started = false
  for i = 0; i < 3; i = i + 1 {
    let d = rest / divisors[i]
    rest = rest % divisors[i]
    if d == 0L {
      if started {
        zero_pending = true
      }
    } else {
      if zero_pending {
        buf.write_char('零')
        zero_pending = false
      }
      buf.write_char(formal_digit(d.to_int()))
      buf.write_char(units[i])
      started = true
    }
  }
  if rest != 0L {
    if zero_pending {
      buf.write_char('零')
    }
    buf.write_char(formal_digit(rest.to_int()))
  }
}

///|
/// Format integer cents as a Chinese financial uppercase amount.
///
/// Examples:
/// - `106460000L` -> `Some("壹佰零陆万肆仟陆佰元整")`
/// - `1200053L` -> `Some("壹万贰仟元伍角叁分")`
/// - `5L` -> `Some("零元零伍分")`
///
/// Returns `None` for negative amounts and for amounts of one
/// trillion yuan or more. `parse_cn_amount_cents` of the result
/// always returns the original cents (round-trip property, covered
/// by tests).
pub fn format_cn_amount_cents(cents : Int64) -> String? {
  if cents < 0L || cents >= 100000000000000L {
    return None
  }
  let yuan = cents / 100L
  let jiao = cents % 100L / 10L
  let fen = cents % 10L
  let buf = StringBuilder()
  if yuan == 0L {
    buf.write_char('零')
  } else {
    let sections : Array[Int64] = [
      yuan / 100000000L,
      yuan / 10000L % 10000L,
      yuan % 10000L,
    ]
    let big_units : Array[Char] = ['亿', '万', ' ']
    let mut started = false
    let mut zero_pending = false
    for i = 0; i < 3; i = i + 1 {
      let section = sections[i]
      if section == 0L {
        if started {
          zero_pending = true
        }
      } else {
        if started && (zero_pending || section < 1000L) {
          buf.write_char('零')
        }
        write_section(buf, section)
        if i < 2 {
          buf.write_char(big_units[i])
        }
        started = true
        zero_pending = false
      }
    }
  }
  buf.write_char('元')
  if jiao == 0L && fen == 0L {
    buf.write_char('整')
  } else if fen == 0L {
    buf.write_char(formal_digit(jiao.to_int()))
    buf.write_string("角整")
  } else if jiao == 0L {
    buf.write_char('零')
    buf.write_char(formal_digit(fen.to_int()))
    buf.write_char('分')
  } else {
    buf.write_char(formal_digit(jiao.to_int()))
    buf.write_char('角')
    buf.write_char(formal_digit(fen.to_int()))
    buf.write_char('分')
  }
  Some(buf.to_string())
}

// ---------------------------------------------------------------------
// Numeric amount parsing and consistency checks
// ---------------------------------------------------------------------

///|
/// Parse an Arabic-numeral amount into integer cents.
///
/// Accepts an optional `¥`/`￥`/`人民币` prefix, thousands separators
/// (`,` or `，`), an optional `元` suffix and an optional fraction of
/// one or two decimal digits. Negative amounts, more than two decimal
/// digits and any other characters yield `None` (strict on purpose:
/// silently rounding a bid price is how mismatches slip through).
///
/// Examples: `"1,064,600.00"` -> `Some(106460000L)`,
/// `"12000.5元"` -> `Some(1200050L)`, `"12.345"` -> `None`.
pub fn parse_numeric_amount_cents(input : String) -> Int64? {
  let mut s = strip_spaces(input)
  if s.has_prefix("人民币") {
    s = s[3:].to_owned()
  }
  if s.has_prefix("¥") || s.has_prefix("￥") {
    s = s[1:].to_owned()
  }
  if s.has_suffix("元") {
    s = s[:s.length() - 1].to_owned()
  }
  let chars = chars_of(s)
  let n = chars.length()
  if n == 0 {
    return None
  }
  let mut yuan : Int64 = 0L
  let mut int_digits = 0
  let mut frac_cents : Int64 = 0L
  let mut frac_digits = 0
  let mut seen_dot = false
  for i = 0; i < n; i = i + 1 {
    let c = chars[i]
    if c == ',' || c == '，' {
      if seen_dot || int_digits == 0 || i == n - 1 {
        return None
      }
      let next = chars[i + 1]
      if !(next >= '0' && next <= '9') {
        return None
      }
    } else if c == '.' || c == '．' {
      if seen_dot || int_digits == 0 {
        return None
      }
      seen_dot = true
    } else if c >= '0' && c <= '9' {
      let d = (c.to_int() - '0'.to_int()).to_int64()
      if seen_dot {
        frac_digits = frac_digits + 1
        if frac_digits > 2 {
          return None
        }
        frac_cents = frac_cents * 10L + d
      } else {
        int_digits = int_digits + 1
        if int_digits > 12 {
          return None
        }
        yuan = yuan * 10L + d
      }
    } else {
      return None
    }
  }
  if int_digits == 0 || (seen_dot && frac_digits == 0) {
    return None
  }
  if frac_digits == 1 {
    frac_cents = frac_cents * 10L
  }
  Some(yuan * 100L + frac_cents)
}

///|
/// Does the Chinese uppercase amount equal `cents`?
/// Unparseable uppercase text never matches.
pub fn amounts_match(cents : Int64, cn_text : String) -> Bool {
  match parse_cn_amount_cents(cn_text) {
    Some(parsed) => parsed == cents
    None => false
  }
}

///|
/// Do an Arabic-numeral amount and a Chinese uppercase amount agree?
/// This is the bid-document check: `amounts_text_match("1,064,600.00",
/// "壹佰零陆万肆仟陆佰元整")` is `true`.
pub fn amounts_text_match(numeric_text : String, cn_text : String) -> Bool {
  match parse_numeric_amount_cents(numeric_text) {
    Some(cents) => amounts_match(cents, cn_text)
    None => false
  }
}

///|
/// Render cents as a plain numeric string with two decimals,
/// e.g. `1200053L` -> `"12000.53"`. Negative input keeps its sign.
pub fn cents_to_numeric_string(cents : Int64) -> String {
  let sign = if cents < 0L { "-" } else { "" }
  // Divide before negating so Int64::MIN does not overflow.
  let yuan = if cents < 0L { -(cents / 100L) } else { cents / 100L }
  let frac = if cents < 0L { -(cents % 100L) } else { cents % 100L }
  let frac_text = if frac < 10L {
    "0" + frac.to_string()
  } else {
    frac.to_string()
  }
  sign + yuan.to_string() + "." + frac_text
}
