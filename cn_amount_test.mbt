///|
/// Black-box tests against the public API.
/// The parse cases are ported from TenderGuard-CN's
/// `tests/test_amounts.py`; format / numeric / consistency cases and
/// the round-trip property are new in this package.
test "parse: valid amounts ported from TenderGuard-CN" {
  debug_inspect(
    @cn_amount.parse_cn_amount_cents("壹佰零陆万肆仟陆佰元整"),
    content="Some(106460000)",
  )
  debug_inspect(
    @cn_amount.parse_cn_amount_cents("伍拾捌万元整"),
    content="Some(58000000)",
  )
  debug_inspect(
    @cn_amount.parse_cn_amount_cents("壹万贰仟元伍角叁分"),
    content="Some(1200053)",
  )
  debug_inspect(
    @cn_amount.parse_cn_amount_cents("人民币壹佰壹拾捌万元整"),
    content="Some(118000000)",
  )
  debug_inspect(
    @cn_amount.parse_cn_amount_cents("贰亿元整"),
    content="Some(20000000000)",
  )
  debug_inspect(
    @cn_amount.parse_cn_amount_cents("拾万元整"),
    content="Some(10000000)",
  )
  debug_inspect(
    @cn_amount.parse_cn_amount_cents("壹佰元整"),
    content="Some(10000)",
  )
}

///|
test "parse: invalid amounts ported from TenderGuard-CN" {
  for text in ["万万", "壹壹万", "拾佰", "", "abc"] {
    assert_true(@cn_amount.parse_cn_amount_cents(text) is None)
  }
}

///|
test "parse: fraction and suffix forms" {
  debug_inspect(
    @cn_amount.parse_cn_amount_cents("零元零伍分"),
    content="Some(5)",
  )
  debug_inspect(
    @cn_amount.parse_cn_amount_cents("零元伍角整"),
    content="Some(50)",
  )
  debug_inspect(
    @cn_amount.parse_cn_amount_cents("壹佰元伍角"),
    content="Some(10050)",
  )
  debug_inspect(
    @cn_amount.parse_cn_amount_cents("壹佰元叁分"),
    content="Some(10003)",
  )
  debug_inspect(
    @cn_amount.parse_cn_amount_cents("壹佰元零叁分"),
    content="Some(10003)",
  )
  debug_inspect(
    @cn_amount.parse_cn_amount_cents("壹佰"),
    content="Some(10000)",
  )
  debug_inspect(
    @cn_amount.parse_cn_amount_cents(" 一百零一 元 整 "),
    content="Some(10100)",
  )
  debug_inspect(
    @cn_amount.parse_cn_amount_cents("两万元整"),
    content="Some(2000000)",
  )
  assert_true(@cn_amount.parse_cn_amount_cents("壹佰元伍角叁") is None)
  assert_true(@cn_amount.parse_cn_amount_cents("元整") is None)
  assert_true(@cn_amount.parse_cn_amount_cents("壹万亿元整") is None)
}

///|
test "parse: yuan as double" {
  debug_inspect(
    @cn_amount.parse_cn_amount_yuan("壹万贰仟元伍角叁分"),
    content="Some(12000.53)",
  )
  assert_true(@cn_amount.parse_cn_amount_yuan("万万") is None)
}

///|
test "format: canonical uppercase amounts" {
  debug_inspect(
    @cn_amount.format_cn_amount_cents(106460000L),
    content="Some(\"壹佰零陆万肆仟陆佰元整\")",
  )
  debug_inspect(
    @cn_amount.format_cn_amount_cents(1200053L),
    content="Some(\"壹万贰仟元伍角叁分\")",
  )
  debug_inspect(
    @cn_amount.format_cn_amount_cents(0L),
    content="Some(\"零元整\")",
  )
  debug_inspect(
    @cn_amount.format_cn_amount_cents(5L),
    content="Some(\"零元零伍分\")",
  )
  debug_inspect(
    @cn_amount.format_cn_amount_cents(50L),
    content="Some(\"零元伍角整\")",
  )
  debug_inspect(
    @cn_amount.format_cn_amount_cents(10010L),
    content="Some(\"壹佰元壹角整\")",
  )
  debug_inspect(
    @cn_amount.format_cn_amount_cents(1001000L),
    content="Some(\"壹万零壹拾元整\")",
  )
  debug_inspect(
    @cn_amount.format_cn_amount_cents(1000100L),
    content="Some(\"壹万零壹元整\")",
  )
  debug_inspect(
    @cn_amount.format_cn_amount_cents(100100000L),
    content="Some(\"壹佰万壹仟元整\")",
  )
  debug_inspect(
    @cn_amount.format_cn_amount_cents(101000000L),
    content="Some(\"壹佰零壹万元整\")",
  )
  debug_inspect(
    @cn_amount.format_cn_amount_cents(10000000100L),
    content="Some(\"壹亿零壹元整\")",
  )
  debug_inspect(
    @cn_amount.format_cn_amount_cents(10001000000L),
    content="Some(\"壹亿零壹万元整\")",
  )
  assert_true(@cn_amount.format_cn_amount_cents(-1L) is None)
  assert_true(@cn_amount.format_cn_amount_cents(100000000000000L) is None)
}

///|
test "round-trip: parse after format is identity" {
  let cases : Array[Int64] = [
    0L, 1L, 5L, 10L, 50L, 99L, 100L, 101L, 110L, 10000L, 10001L, 10010L, 10100L,
    100000L, 1001000L, 106460000L, 1200053L, 58000000L, 118000000L, 20000000000L,
    99999999999999L,
  ]
  for cents in cases {
    match @cn_amount.format_cn_amount_cents(cents) {
      Some(text) =>
        match @cn_amount.parse_cn_amount_cents(text) {
          Some(back) => assert_true(back == cents)
          None => assert_true(false)
        }
      None => assert_true(false)
    }
  }
  // Sweep a range hitting many zero patterns.
  let mut cents : Int64 = 0L
  while cents < 200000L {
    match @cn_amount.format_cn_amount_cents(cents) {
      Some(text) =>
        match @cn_amount.parse_cn_amount_cents(text) {
          Some(back) => assert_true(back == cents)
          None => assert_true(false)
        }
      None => assert_true(false)
    }
    cents = cents + 997L
  }
}

///|
test "numeric: parse Arabic-numeral amounts" {
  debug_inspect(
    @cn_amount.parse_numeric_amount_cents("1,064,600.00"),
    content="Some(106460000)",
  )
  debug_inspect(
    @cn_amount.parse_numeric_amount_cents("12000.5元"),
    content="Some(1200050)",
  )
  debug_inspect(
    @cn_amount.parse_numeric_amount_cents("¥580000"),
    content="Some(58000000)",
  )
  debug_inspect(
    @cn_amount.parse_numeric_amount_cents("人民币1180000.00元"),
    content="Some(118000000)",
  )
  debug_inspect(
    @cn_amount.parse_numeric_amount_cents("0.05"),
    content="Some(5)",
  )
  for text in ["12.345", "-100", "abc", "", "1.2.3", ".5", "100.", "1,2.3,4"] {
    assert_true(@cn_amount.parse_numeric_amount_cents(text) is None)
  }
}

///|
test "consistency: numeric vs uppercase" {
  assert_true(
    @cn_amount.amounts_text_match(
      "1,064,600.00", "壹佰零陆万肆仟陆佰元整",
    ),
  )
  assert_true(
    @cn_amount.amounts_text_match("12000.53", "壹万贰仟元伍角叁分"),
  )
  assert_true(
    !@cn_amount.amounts_text_match(
      "1064601.00", "壹佰零陆万肆仟陆佰元整",
    ),
  )
  assert_true(
    !@cn_amount.amounts_text_match("12000.53", "壹万贰仟元伍角肆分"),
  )
  assert_true(!@cn_amount.amounts_text_match("abc", "壹佰元整"))
  assert_true(!@cn_amount.amounts_text_match("100.00", "万万"))
  assert_true(@cn_amount.amounts_match(10000L, "壹佰元整"))
  assert_true(!@cn_amount.amounts_match(10001L, "壹佰元整"))
}

///|
test "cents to numeric string" {
  debug_inspect(
    @cn_amount.cents_to_numeric_string(1200053L),
    content="\"12000.53\"",
  )
  debug_inspect(@cn_amount.cents_to_numeric_string(5L), content="\"0.05\"")
  debug_inspect(
    @cn_amount.cents_to_numeric_string(10000L),
    content="\"100.00\"",
  )
  debug_inspect(@cn_amount.cents_to_numeric_string(-105L), content="\"-1.05\"")
}
