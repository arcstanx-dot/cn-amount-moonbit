///|
/// Runnable demo: parse, format and cross-check a few amounts.
/// Run with `moon run cmd/main` from the project root.
fn main {
  let samples : Array[(String, String)] = [
    ("1,064,600.00", "壹佰零陆万肆仟陆佰元整"),
    ("12000.53", "壹万贰仟元伍角叁分"),
    ("580000", "伍拾捌万元整"),
    ("1064601.00", "壹佰零陆万肆仟陆佰元整"),
  ]
  for (numeric, uppercase) in samples {
    let verdict = if @cn_amount.amounts_text_match(numeric, uppercase) {
      "MATCH 一致"
    } else {
      "MISMATCH 不一致"
    }
    println("\{numeric}  vs  \{uppercase}  ->  \{verdict}")
  }
  match @cn_amount.format_cn_amount_cents(118000000L) {
    Some(text) => println("118000000 cents -> \{text}")
    None => println("format failed")
  }
  match @cn_amount.parse_cn_amount_cents("人民币壹佰壹拾捌万元整") {
    Some(cents) =>
      println(
        "人民币壹佰壹拾捌万元整 -> \{@cn_amount.cents_to_numeric_string(cents)} yuan",
      )
    None => println("parse failed")
  }
}
