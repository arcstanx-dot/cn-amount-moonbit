///|
/// Example: check the total price in a bid document / contract,
/// where the amount is written twice — Arabic numerals and Chinese
/// financial uppercase characters — and the two must agree.
///
/// Run from the project root:
///
///     moon run examples/bid_check
///
/// It shows the typed API end to end: `cross_check` for the verdict,
/// `ValidationResult::message` / `AmountError::message` for text a
/// reviewer can act on, strict-mode validation of the uppercase
/// form, and `normalize_uppercase` to canonicalize a loose but
/// unambiguous writing.
fn main {
  // (numeric amount as printed, uppercase amount as printed)
  let cases : Array[(String, String)] = [
    // Consistent pair.
    ("1,286,500.00", "壹佰贰拾捌万陆仟伍佰元整"),
    // Uppercase is 10 yuan higher — the classic pre-submission catch.
    ("1,286,500.00", "壹佰贰拾捌万陆仟伍佰壹拾元整"),
    // Malformed uppercase: duplicated unit.
    ("100.00", "壹佰佰元整"),
    // Malformed numeric side: three decimals must not silently round.
    ("12000.535", "壹万贰仟元伍角叁分"),
  ]
  for (numeric, uppercase) in cases {
    let result = @cn_amount.cross_check(numeric, uppercase)
    println("\{numeric}  vs  \{uppercase}")
    println("  -> \{result.message()}")
  }

  // Strict mode enforces the formal financial grammar; compatible
  // mode also accepts common variants such as 一百零一元.
  match @cn_amount.validate_uppercase("壹佰零壹元整", Strict) {
    Ok(_) => println("严格模式：壹佰零壹元整 写法规范")
    Err(err) => println("严格模式：\{err.message()}")
  }
  match @cn_amount.normalize_uppercase("一百零一元") {
    Ok(canonical) => println("一百零一元 规范化为 \{canonical}")
    Err(err) => println("规范化失败：\{err.message()}")
  }
}
