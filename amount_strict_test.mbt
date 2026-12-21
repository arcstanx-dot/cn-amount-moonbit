///|
/// Typed-error and strict-mode behaviour (hand-written cases).

///|
test "strict: typed errors carry positions" {
  assert_true(
    @cn_amount.parse_uppercase("壹佰佰元整", @cn_amount.ParseMode::Strict) ==
    Err(@cn_amount.AmountError::DuplicateUnit(2)),
  )
  assert_true(
    @cn_amount.parse_uppercase(
      "壹拾贰拾元整",
      @cn_amount.ParseMode::Strict,
    ) ==
    Err(@cn_amount.AmountError::DuplicateUnit(3)),
  )
  assert_true(
    @cn_amount.parse_uppercase("拾万元整", @cn_amount.ParseMode::Strict) ==
    Err(@cn_amount.AmountError::MissingDigits(0)),
  )
  assert_true(
    @cn_amount.parse_uppercase("壹壹万元整", @cn_amount.ParseMode::Strict) ==
    Err(@cn_amount.AmountError::UnexpectedDigit(1)),
  )
  assert_true(
    @cn_amount.parse_uppercase("拾佰元整", @cn_amount.ParseMode::Compatible) ==
    Err(@cn_amount.AmountError::InvalidUnitOrder(1)),
  )
  assert_true(
    @cn_amount.parse_uppercase("", @cn_amount.ParseMode::Strict) ==
    Err(@cn_amount.AmountError::EmptyInput),
  )
  assert_true(
    @cn_amount.parse_uppercase("负壹佰元整", @cn_amount.ParseMode::Strict) ==
    Err(@cn_amount.AmountError::NegativeNotSupported),
  )
  assert_true(
    @cn_amount.parse_uppercase("壹佰元ABC", @cn_amount.ParseMode::Compatible)
    is Err(@cn_amount.AmountError::InvalidFraction(_)),
  )
  // Position counts past the 人民币 prefix.
  assert_true(
    @cn_amount.parse_uppercase(
      "人民币壹佰佰元整",
      @cn_amount.ParseMode::Strict,
    ) ==
    Err(@cn_amount.AmountError::DuplicateUnit(5)),
  )
}

///|
test "strict vs compatible acceptance" {
  // Compatible accepts common variants; strict does not.
  assert_true(
    @cn_amount.parse_uppercase("拾万元整", @cn_amount.ParseMode::Compatible)
    is Ok(_),
  )
  assert_true(
    @cn_amount.parse_uppercase("拾万元整", @cn_amount.ParseMode::Strict)
    is Err(_),
  )
  assert_true(
    @cn_amount.parse_uppercase(
      "一百零一元整",
      @cn_amount.ParseMode::Compatible,
    )
    is Ok(_),
  )
  assert_true(
    @cn_amount.parse_uppercase(
      "一百零一元整",
      @cn_amount.ParseMode::Strict,
    )
    is Err(_),
  )
  assert_true(
    @cn_amount.parse_uppercase("壹佰", @cn_amount.ParseMode::Compatible)
    is Ok(_),
  )
  assert_true(
    @cn_amount.parse_uppercase("壹佰", @cn_amount.ParseMode::Strict) is Err(_),
  )
  // Canonical strict forms pass strict.
  for
    text in [
      "零元整", "壹佰元整", "壹佰零壹元整", "壹万元零壹分", "壹亿零壹元整",
      "壹元伍角整", "壹元零伍分", "壹佰万壹仟元整", "人民币壹佰壹拾捌万元整",
      "玖仟玖佰玖拾玖亿玖仟玖佰玖拾玖万玖仟玖佰玖拾玖元玖角玖分",
    ] {
    assert_true(
      @cn_amount.parse_uppercase(text, @cn_amount.ParseMode::Strict) is Ok(_),
    )
  }
}

///|
test "decimal: overflow and negative are typed" {
  assert_true(
    @cn_amount.parse_decimal("1000000000000.00") ==
    Err(@cn_amount.AmountError::Overflow),
  )
  assert_true(
    @cn_amount.parse_decimal("99999999999999999999") ==
    Err(@cn_amount.AmountError::Overflow),
  )
  assert_true(
    @cn_amount.parse_decimal("-1.00") ==
    Err(@cn_amount.AmountError::NegativeNotSupported),
  )
  assert_true(
    @cn_amount.parse_decimal("1.234")
    is Err(@cn_amount.AmountError::InvalidFraction(_)),
  )
  match @cn_amount.parse_decimal("999999999999.99") {
    Ok(amount) => assert_true(amount.to_cents() == 99999999999999L)
    Err(_) => assert_true(false)
  }
}

///|
test "format: typed errors and Int64 minimum" {
  assert_true(
    @cn_amount.format_uppercase(@cn_amount.Amount::from_cents(-100L)) ==
    Err(@cn_amount.AmountError::NegativeNotSupported),
  )
  assert_true(
    @cn_amount.format_uppercase(@cn_amount.Amount::from_cents(100000000000000L)) ==
    Err(@cn_amount.AmountError::Overflow),
  )
  // cents_to_numeric_string must not overflow on Int64::MIN.
  assert_true(
    @cn_amount.cents_to_numeric_string(-9223372036854775808L) ==
    "-92233720368547758.08",
  )
  assert_true(
    @cn_amount.format_decimal(@cn_amount.Amount::from_cents(1200053L)) ==
    "12000.53",
  )
}

///|
test "cross_check distinguishes mismatch from parse failure" {
  assert_true(
    @cn_amount.cross_check("1286500.00", "壹佰贰拾捌万陆仟伍佰元整") ==
    @cn_amount.ValidationResult::Match,
  )
  assert_true(
    @cn_amount.cross_check(
      "1286500.00", "壹佰贰拾捌万陆仟伍佰壹拾元整",
    ) ==
    @cn_amount.ValidationResult::Mismatch(1000L),
  )
  assert_true(
    @cn_amount.cross_check("abc", "壹佰元整")
    is @cn_amount.ValidationResult::InvalidNumeric(_),
  )
  assert_true(
    @cn_amount.cross_check("100.00", "万万")
    is @cn_amount.ValidationResult::InvalidUppercase(_),
  )
}

///|
test "normalize canonicalizes compatible input" {
  assert_true(
    @cn_amount.normalize_uppercase("一百零一元") ==
    Ok("壹佰零壹元整"),
  )
  assert_true(
    @cn_amount.normalize_uppercase("拾万元") == Ok("壹拾万元整"),
  )
  assert_true(@cn_amount.normalize_uppercase("万万") is Err(_))
}

///|
test "error and validation messages are human-readable" {
  // DuplicateUnit(2) -> 1-based position 3 in the message.
  assert_true(
    @cn_amount.AmountError::DuplicateUnit(2).message() ==
    "第3个字符处单位重复",
  )
  assert_true(@cn_amount.AmountError::EmptyInput.message() == "金额为空")
  assert_true(
    @cn_amount.AmountError::Overflow.message() ==
    "金额超出支持范围（须小于壹万亿元）",
  )
  assert_true(
    @cn_amount.ValidationResult::Match.message() == "大小写金额一致",
  )
  assert_true(
    @cn_amount.ValidationResult::Mismatch(1000L).message() ==
    "大小写金额不一致：大写金额比数字金额多 10.00 元",
  )
  assert_true(
    @cn_amount.ValidationResult::Mismatch(-53L).message() ==
    "大小写金额不一致：大写金额比数字金额少 0.53 元",
  )
  // End to end: a real parse failure surfaces through cross_check.
  match @cn_amount.cross_check("100.00", "壹佰佰元整") {
    InvalidUppercase(err) =>
      assert_true(err.message() == "第3个字符处单位重复")
    _ => assert_true(false)
  }
}
