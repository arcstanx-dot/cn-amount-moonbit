///|
/// Property verification, fixed-seed and reproducible:
/// - 100,000 consecutive cents values (0..99,999) round-trip
///   format -> strict parse;
/// - 100,000 pseudo-random cents values across the full supported
///   range round-trip the same way (LCG, seed 20261221);
/// - 50,000 mutated amounts (valid text + trailing 万） are all
///   rejected in both modes;
/// - normalize is idempotent on a sampled subset.
/// Total: 250,000 property iterations per `moon test` run.

///|
fn lcg_next(state : Int32) -> Int32 {
  // Numerical Recipes LCG constants, masked to 31 bits.
  let next = state * 1103515245 + 12345
  next & 0x7fffffff
}

///|
test "property: 100k consecutive round trips" {
  let mut cents : Int64 = 0L
  while cents < 100000L {
    match @cn_amount.format_uppercase(@cn_amount.Amount::from_cents(cents)) {
      Ok(text) =>
        match @cn_amount.parse_uppercase(text, @cn_amount.ParseMode::Strict) {
          Ok(back) => assert_true(back.to_cents() == cents)
          Err(_) => assert_true(false)
        }
      Err(_) => assert_true(false)
    }
    cents = cents + 1L
  }
}

///|
test "property: 100k random full-range round trips" {
  let mut state = 20261221
  for _ in 0..<100000 {
    state = lcg_next(state)
    let hi = (state % 1000000).to_int64()
    state = lcg_next(state)
    let lo = (state % 100000000).to_int64()
    let cents = hi * 100000000L + lo
    match @cn_amount.format_uppercase(@cn_amount.Amount::from_cents(cents)) {
      Ok(text) =>
        match @cn_amount.parse_uppercase(text, @cn_amount.ParseMode::Strict) {
          Ok(back) => assert_true(back.to_cents() == cents)
          Err(_) => assert_true(false)
        }
      Err(_) => assert_true(false)
    }
  }
}

///|
test "property: 50k mutated amounts rejected" {
  let mut cents : Int64 = 0L
  while cents < 100000L {
    match @cn_amount.format_uppercase(@cn_amount.Amount::from_cents(cents)) {
      Ok(text) => {
        let mutated = text + "万"
        assert_true(
          @cn_amount.parse_uppercase(mutated, @cn_amount.ParseMode::Compatible)
          is Err(_),
        )
        assert_true(
          @cn_amount.parse_uppercase(mutated, @cn_amount.ParseMode::Strict)
          is Err(_),
        )
      }
      Err(_) => assert_true(false)
    }
    cents = cents + 2L
  }
}

///|
test "property: normalize idempotent (sampled)" {
  let mut cents : Int64 = 0L
  while cents < 1000000L {
    match @cn_amount.format_uppercase(@cn_amount.Amount::from_cents(cents)) {
      Ok(text) =>
        match @cn_amount.normalize_uppercase(text) {
          Ok(once) =>
            match @cn_amount.normalize_uppercase(once) {
              Ok(twice) => assert_true(once == twice && once == text)
              Err(_) => assert_true(false)
            }
          Err(_) => assert_true(false)
        }
      Err(_) => assert_true(false)
    }
    cents = cents + 997L
  }
}
