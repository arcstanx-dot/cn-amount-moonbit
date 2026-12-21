/// Typed, strict API layer on top of the core parser in
/// `cn_amount.mbt`.
///
/// The original `Option`-returning functions stay for compatibility.
/// This layer adds what financial software actually needs:
///
/// - `Amount`: integer cents as the single source of truth, never a
///   float.
/// - `AmountError`: *why* an amount was rejected, with the character
///   position (0-based, counted in characters of the input after
///   trimming leading/trailing whitespace; in `Compatible` mode
///   internal whitespace is removed first, so positions refer to the
///   whitespace-free text).
/// - `ParseMode::Strict`: formal financial grammar only （壹贰叁…,
///   拾佰仟， mandatory `元`, canonical `角/分/整` forms, no implicit
///   digit before a unit, no doubled `零`). `Compatible` accepts the
///   common variants the core parser has always accepted （一二两，
///   whitespace anywhere, optional `元`, `正` suffix, `拾万`).
///   Neither mode ever silently corrects an illegal amount.
/// - `ValidationResult`: "the two amounts disagree by N cents" is a
///   different outcome from "one of them does not parse", and the API
///   keeps them apart.
///
/// Range policy (both modes): 0 up to but not including one trillion
/// yuan (10^12 yuan = 10^14 cents); there is no `兆` unit. Negative
/// amounts are rejected with `NegativeNotSupported`, out-of-range
/// amounts with `Overflow` — detected before any multiplication that
/// could wrap `Int64`, never after.

// ---------------------------------------------------------------------
// Types
// ---------------------------------------------------------------------

///|
/// An amount of money as exact integer cents （分）.
#derive(Eq, Debug)
pub struct Amount {
  cents : Int64
}

///|
pub fn Amount::from_cents(cents : Int64) -> Amount {
  { cents, }
}

///|
pub fn Amount::to_cents(self : Amount) -> Int64 {
  self.cents
}

///|
/// Why an amount was rejected. `Int` payloads are 0-based character
/// positions (see module docs).
#derive(Eq, Debug)
pub(all) enum AmountError {
  /// Input was empty (or only whitespace / a bare `人民币` prefix).
  EmptyInput
  /// Character that cannot appear in an amount at this position.
  InvalidCharacter(Int32)
  /// A digit directly follows a non-zero digit (`壹壹万`).
  UnexpectedDigit(Int32)
  /// The same unit appears twice in one section (`壹佰佰元`, `壹万万元`).
  DuplicateUnit(Int32)
  /// Units out of descending order (`拾佰`, `壹万亿`).
  InvalidUnitOrder(Int32)
  /// `零` where the grammar forbids it (`零零壹元`, `壹佰零拾元`,
  /// `壹拾零元` in strict mode).
  InvalidZeroPlacement(Int32)
  /// Malformed `角/分` fraction (`壹元伍角伍角`, `壹元整伍分`,
  /// strict-mode `壹元伍角零分`).
  InvalidFraction(Int32)
  /// A unit with no digit before it where one is required
  /// (strict-mode `拾万元`, bare `万元`).
  MissingDigits(Int32)
  /// Content after a complete amount (`壹佰元整伍分` fraction aside,
  /// e.g. a second `元`).
  TrailingContent(Int32)
  /// Amount at or above one trillion yuan, or a numeric literal
  /// whose cents would overflow the supported range.
  Overflow
  /// Negative amounts are not supported by this library.
  NegativeNotSupported
}

///|
/// Parsing strictness. See module docs.
#derive(Eq, Debug)
pub(all) enum ParseMode {
  Strict
  Compatible
}

///|
/// Outcome of cross-checking a numeric amount against an uppercase
/// amount. A mismatch is not a parse error.
#derive(Eq, Debug)
pub(all) enum ValidationResult {
  /// Both sides parse and are equal.
  Match
  /// Both sides parse but differ; payload is
  /// `uppercase_cents - numeric_cents`.
  Mismatch(Int64)
  /// The numeric side does not parse.
  InvalidNumeric(AmountError)
  /// The uppercase side does not parse.
  InvalidUppercase(AmountError)
}

///|
/// Human-readable Chinese explanation of an error, for showing to
/// end users (e.g. in a bid-document checker UI) instead of a raw
/// enum value. Positions are converted to 1-based character numbers
/// so they match what a person counts in the original text.
pub fn AmountError::message(self : AmountError) -> String {
  fn at(pos : Int32, what : String) -> String {
    "第\{pos + 1}个字符\{what}"
  }

  match self {
    EmptyInput => "金额为空"
    InvalidCharacter(pos) => at(pos, "不是金额中允许的字符")
    UnexpectedDigit(pos) =>
      at(pos, "处数字重复出现，数字后应跟单位")
    DuplicateUnit(pos) => at(pos, "处单位重复")
    InvalidUnitOrder(pos) =>
      at(pos, "处单位顺序不正确，单位应从大到小")
    InvalidZeroPlacement(pos) =>
      at(pos, "处“零”的位置不符合财务大写规范")
    InvalidFraction(pos) => at(pos, "处角/分写法不正确")
    MissingDigits(pos) => at(pos, "处单位前缺少数字")
    TrailingContent(pos) => at(pos, "处有多余内容，金额已经完整")
    Overflow => "金额超出支持范围（须小于壹万亿元）"
    NegativeNotSupported => "不支持负数金额"
  }
}

///|
/// Human-readable Chinese summary of a `cross_check` outcome.
/// A mismatch reports the signed difference in yuan
/// (uppercase minus numeric), formatted exactly from integer cents.
pub fn ValidationResult::message(self : ValidationResult) -> String {
  match self {
    Match => "大小写金额一致"
    Mismatch(diff_cents) =>
      if diff_cents > 0L {
        "大小写金额不一致：大写金额比数字金额多 " +
        cents_to_numeric_string(diff_cents) +
        " 元"
      } else {
        "大小写金额不一致：大写金额比数字金额少 " +
        cents_to_numeric_string(-diff_cents) +
        " 元"
      }
    InvalidNumeric(err) => "数字金额无法解析：" + err.message()
    InvalidUppercase(err) => "大写金额无法解析：" + err.message()
  }
}

// ---------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------

///|
fn trim_spaces(s : String) -> String {
  let chars = chars_of(s)
  let mut lo = 0
  let mut hi = chars.length()
  while lo < hi && is_space(chars[lo]) {
    lo = lo + 1
  }
  while hi > lo && is_space(chars[hi - 1]) {
    hi = hi - 1
  }
  let buf = StringBuilder()
  for i = lo; i < hi; i = i + 1 {
    buf.write_char(chars[i])
  }
  buf.to_string()
}

///|
fn is_formal_digit(c : Char) -> Bool {
  match c {
    '零'
    | '壹'
    | '贰'
    | '叁'
    | '肆'
    | '伍'
    | '陆'
    | '柒'
    | '捌'
    | '玖' => true
    _ => false
  }
}

///|
fn is_formal_small_unit(c : Char) -> Bool {
  c == '拾' || c == '佰' || c == '仟'
}

// ---------------------------------------------------------------------
// Uppercase parsing with typed errors
// ---------------------------------------------------------------------

///|
/// Validate the integer-part grammar, returning the first error.
/// `chars[0..int_end]` is the integer part.
fn validate_int_part(
  chars : Array[Char],
  int_end : Int32,
  mode : ParseMode,
) -> AmountError? {
  let strict = mode == Strict
  let mut last_small : Int32? = None
  let mut last_big : Int64? = None
  let mut section_has_value = false
  let mut pending_digit : Int32? = None
  let mut prev_was_zero = false
  for i = 0; i < int_end; i = i + 1 {
    let c = chars[i]
    match digit_value(c) {
      Some(d) => {
        if strict && !is_formal_digit(c) {
          return Some(InvalidCharacter(i))
        }
        match pending_digit {
          Some(p) if p != 0 => return Some(UnexpectedDigit(i))
          _ => ()
        }
        if strict && d == 0 && prev_was_zero {
          return Some(InvalidZeroPlacement(i))
        }
        // A zero directly before 元 is only the amount 零元 itself.
        if strict && d == 0 && i == int_end - 1 && int_end > 1 {
          return Some(InvalidZeroPlacement(i))
        }
        pending_digit = Some(d)
        prev_was_zero = d == 0
        if d != 0 {
          section_has_value = true
        }
      }
      None =>
        match small_unit_value(c) {
          Some(unit) => {
            if strict && !is_formal_small_unit(c) {
              return Some(InvalidCharacter(i))
            }
            match last_small {
              Some(last) if unit == last => return Some(DuplicateUnit(i))
              Some(last) if unit > last => return Some(InvalidUnitOrder(i))
              _ => ()
            }
            match pending_digit {
              None => if strict { return Some(MissingDigits(i)) }
              Some(0) => if strict { return Some(InvalidZeroPlacement(i)) }
              _ => ()
            }
            last_small = Some(unit)
            section_has_value = true
            pending_digit = None
            prev_was_zero = false
          }
          None =>
            match big_unit_value(c) {
              Some(unit) => {
                match last_big {
                  Some(last) if unit == last => return Some(DuplicateUnit(i))
                  Some(last) if unit > last => return Some(InvalidUnitOrder(i))
                  _ => ()
                }
                if !section_has_value && pending_digit is None {
                  return Some(MissingDigits(i))
                }
                if strict {
                  match pending_digit {
                    Some(0) => return Some(InvalidZeroPlacement(i))
                    _ => ()
                  }
                }
                last_big = Some(unit)
                last_small = None
                section_has_value = false
                pending_digit = None
                prev_was_zero = false
              }
              None => return Some(InvalidCharacter(i))
            }
        }
    }
  }
  None
}

///|
/// Parse a Chinese uppercase amount with typed errors.
///
/// `Strict` example: `"壹佰佰元整"` ->
/// `Err(DuplicateUnit(2))`; `"拾万元整"` ->
/// `Err(MissingDigits(0))` (write `壹拾万元整`).
/// `Compatible` accepts the latter as 100,000 yuan.
pub fn parse_uppercase(
  input : String,
  mode : ParseMode,
) -> Result[Amount, AmountError] {
  let strict = mode == Strict
  let trimmed = trim_spaces(input)
  if trimmed.length() == 0 {
    return Err(EmptyInput)
  }
  // Strict mode: whitespace inside the amount is an error, reported
  // at its position in the trimmed input.
  if strict {
    let raw = chars_of(trimmed)
    for i = 0; i < raw.length(); i = i + 1 {
      if is_space(raw[i]) {
        return Err(InvalidCharacter(i))
      }
    }
  }
  let mut s = if strict { trimmed } else { strip_spaces(trimmed) }
  if s.has_prefix("负") || s.has_prefix("-") {
    return Err(NegativeNotSupported)
  }
  let mut offset = 0
  if s.has_prefix("人民币") {
    s = s[3:].to_owned()
    offset = 3
  }
  if s.length() == 0 {
    return Err(EmptyInput)
  }
  // 整/正 suffix handling.
  let mut zheng = false
  if strict {
    if s.has_suffix("正") {
      return Err(InvalidCharacter(offset + s.length() - 1))
    }
    if s.has_suffix("整") {
      zheng = true
      s = s[:s.length() - 1].to_owned()
    }
  } else {
    while s.has_suffix("整") || s.has_suffix("正") {
      zheng = true
      s = s[:s.length() - 1].to_owned()
    }
  }
  let chars = chars_of(s)
  let n = chars.length()
  if n == 0 {
    return Err(EmptyInput)
  }
  // Locate 元; more than one is trailing content.
  let mut yuan_at = -1
  for i = 0; i < n; i = i + 1 {
    if chars[i] == '元' {
      if yuan_at >= 0 {
        return Err(TrailingContent(offset + i))
      }
      yuan_at = i
    }
  }
  let mut int_end = n
  if yuan_at >= 0 {
    int_end = yuan_at
    // Validate the fraction text after 元.
    let rest = n - yuan_at - 1
    let frac_at = offset + yuan_at + 1
    if rest == 0 {
      ()
    } else if rest == 2 && chars[n - 1] == '角' {
      match frac_digit_value(chars[n - 2]) {
        None => return Err(InvalidFraction(frac_at))
        Some(d) =>
          if strict && (d == 0 || !is_formal_digit(chars[n - 2])) {
            return Err(InvalidFraction(frac_at))
          }
      }
      if strict && !zheng {
        // Canonical strict form is X角整 when there is no 分.
        return Err(InvalidFraction(frac_at))
      }
    } else if rest == 2 && chars[n - 1] == '分' {
      match frac_digit_value(chars[n - 2]) {
        None => return Err(InvalidFraction(frac_at))
        Some(d) =>
          if strict && (d == 0 || !is_formal_digit(chars[n - 2])) {
            return Err(InvalidFraction(frac_at))
          }
      }
      if strict {
        // Canonical strict form needs 零 before a lone 分 digit
        // (壹佰元零叁分), and 整 never accompanies 分.
        return Err(InvalidFraction(frac_at))
      }
    } else if rest == 3 && chars[yuan_at + 1] == '零' && chars[n - 1] == '分' {
      match frac_digit_value(chars[n - 2]) {
        None => return Err(InvalidFraction(frac_at + 1))
        Some(d) =>
          if strict && (d == 0 || !is_formal_digit(chars[n - 2])) {
            return Err(InvalidFraction(frac_at + 1))
          }
      }
      if strict && zheng {
        return Err(InvalidFraction(frac_at))
      }
    } else if rest == 4 && chars[yuan_at + 2] == '角' && chars[n - 1] == '分' {
      match
        (frac_digit_value(chars[yuan_at + 1]), frac_digit_value(chars[n - 2])) {
        (Some(jiao), Some(fen)) =>
          if strict &&
            (
              jiao == 0 ||
              fen == 0 ||
              !is_formal_digit(chars[yuan_at + 1]) ||
              !is_formal_digit(chars[n - 2])
            ) {
            return Err(InvalidFraction(frac_at))
          }
        _ => return Err(InvalidFraction(frac_at))
      }
      if strict && zheng {
        return Err(InvalidFraction(frac_at))
      }
    } else {
      return Err(InvalidFraction(frac_at))
    }
  } else if strict {
    // Strict amounts must carry 元.
    return Err(InvalidFraction(offset + n))
  }
  if int_end == 0 {
    return Err(MissingDigits(offset))
  }
  match validate_int_part(chars, int_end, mode) {
    Some(err) => {
      // Re-base positions past a 人民币 prefix.
      let rebased = match err {
        InvalidCharacter(p) => InvalidCharacter(p + offset)
        UnexpectedDigit(p) => UnexpectedDigit(p + offset)
        DuplicateUnit(p) => DuplicateUnit(p + offset)
        InvalidUnitOrder(p) => InvalidUnitOrder(p + offset)
        InvalidZeroPlacement(p) => InvalidZeroPlacement(p + offset)
        InvalidFraction(p) => InvalidFraction(p + offset)
        MissingDigits(p) => MissingDigits(p + offset)
        TrailingContent(p) => TrailingContent(p + offset)
        other => other
      }
      return Err(rebased)
    }
    None => ()
  }
  // Grammar is valid; the core parser computes the value. Its only
  // remaining rejection is the supported-range cap.
  match parse_cn_amount_cents(input) {
    Some(cents) => Ok(Amount::from_cents(cents))
    None => Err(Overflow)
  }
}

///|
/// Is this a well-formed uppercase amount under `mode`?
pub fn validate_uppercase(
  input : String,
  mode : ParseMode,
) -> Result[Unit, AmountError] {
  match parse_uppercase(input, mode) {
    Ok(_) => Ok(())
    Err(e) => Err(e)
  }
}

///|
/// Canonical form: parse (compatible) and re-format, e.g.
/// `"一百零一元"` -> `Ok("壹佰零壹元整")`. Idempotent on inputs it
/// accepts.
pub fn normalize_uppercase(input : String) -> Result[String, AmountError] {
  match parse_uppercase(input, Compatible) {
    Ok(amount) => format_uppercase(amount)
    Err(e) => Err(e)
  }
}

// ---------------------------------------------------------------------
// Numeric parsing with typed errors and pre-checked overflow
// ---------------------------------------------------------------------

///|
/// Parse an Arabic-numeral amount with typed errors. Same accepted
/// forms as `parse_numeric_amount_cents`, plus: a leading `-`/`负`
/// reports `NegativeNotSupported`, and magnitudes at or above one
/// trillion yuan report `Overflow` (checked before each
/// multiply-add, so no `Int64` wraparound is possible).
pub fn parse_decimal(input : String) -> Result[Amount, AmountError] {
  let trimmed = trim_spaces(input)
  if trimmed.length() == 0 {
    return Err(EmptyInput)
  }
  if trimmed.has_prefix("-") || trimmed.has_prefix("负") {
    return Err(NegativeNotSupported)
  }
  let mut s = strip_spaces(trimmed)
  let mut offset = 0
  if s.has_prefix("人民币") {
    s = s[3:].to_owned()
    offset = 3
  }
  if s.has_prefix("¥") || s.has_prefix("￥") {
    s = s[1:].to_owned()
    offset = offset + 1
  }
  if s.has_suffix("元") {
    s = s[:s.length() - 1].to_owned()
  }
  let chars = chars_of(s)
  let n = chars.length()
  if n == 0 {
    return Err(EmptyInput)
  }
  // Supported range: yuan < 10^12, i.e. cents < 10^14.
  let max_yuan : Int64 = 999999999999L
  let mut yuan : Int64 = 0L
  let mut int_digits = 0
  let mut frac_cents : Int64 = 0L
  let mut frac_digits = 0
  let mut seen_dot = false
  for i = 0; i < n; i = i + 1 {
    let c = chars[i]
    if c == ',' || c == '，' {
      if seen_dot || int_digits == 0 || i == n - 1 {
        return Err(InvalidCharacter(offset + i))
      }
      let next = chars[i + 1]
      if !(next >= '0' && next <= '9') {
        return Err(InvalidCharacter(offset + i))
      }
    } else if c == '.' || c == '．' {
      if seen_dot || int_digits == 0 {
        return Err(InvalidCharacter(offset + i))
      }
      seen_dot = true
    } else if c >= '0' && c <= '9' {
      let d = (c.to_int() - '0'.to_int()).to_int64()
      if seen_dot {
        frac_digits = frac_digits + 1
        if frac_digits > 2 {
          return Err(InvalidFraction(offset + i))
        }
        frac_cents = frac_cents * 10L + d
      } else {
        int_digits = int_digits + 1
        // Pre-check: yuan * 10 + d must stay <= max_yuan.
        if yuan > (max_yuan - d) / 10L {
          return Err(Overflow)
        }
        yuan = yuan * 10L + d
      }
    } else {
      return Err(InvalidCharacter(offset + i))
    }
  }
  if int_digits == 0 {
    return Err(MissingDigits(offset))
  }
  if seen_dot && frac_digits == 0 {
    return Err(InvalidFraction(offset + n))
  }
  if frac_digits == 1 {
    frac_cents = frac_cents * 10L
  }
  Ok(Amount::from_cents(yuan * 100L + frac_cents))
}

// ---------------------------------------------------------------------
// Formatting and cross-checking
// ---------------------------------------------------------------------

///|
/// Format an `Amount` as canonical uppercase text, with typed
/// errors for negative / out-of-range values.
pub fn format_uppercase(amount : Amount) -> Result[String, AmountError] {
  if amount.cents < 0L {
    return Err(NegativeNotSupported)
  }
  match format_cn_amount_cents(amount.cents) {
    Some(text) => Ok(text)
    None => Err(Overflow)
  }
}

///|
/// Format an `Amount` as a plain numeric string (`"12000.53"`).
/// Exact for every `Int64` cents value, including the minimum.
pub fn format_decimal(amount : Amount) -> String {
  cents_to_numeric_string(amount.cents)
}

///|
/// Cross-check a numeric amount against an uppercase amount
/// (compatible mode), distinguishing mismatch from parse failure.
/// `cross_check("1286500.00", "壹佰贰拾捌万陆仟伍佰壹拾元整")` is
/// `Mismatch(1000)` — the uppercase side is 10.00 yuan higher.
pub fn cross_check(numeric_text : String, cn_text : String) -> ValidationResult {
  match parse_decimal(numeric_text) {
    Err(e) => InvalidNumeric(e)
    Ok(numeric) =>
      match parse_uppercase(cn_text, Compatible) {
        Err(e) => InvalidUppercase(e)
        Ok(upper) =>
          if upper.cents == numeric.cents {
            Match
          } else {
            Mismatch(upper.cents - numeric.cents)
          }
      }
  }
}
