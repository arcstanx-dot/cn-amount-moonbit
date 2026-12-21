# 使用指南 / Usage Guide

`cn_amount` 处理人民币中文大写金额：解析、格式化、大小写核对。
金额内部一律用整数分（`Int64`）表示，不用浮点，不会静默四舍五入。
支持范围：0 到小于壹万亿元（无“兆”单位），负数明确报错。

## 快速开始

```moonbit
let cents = @cn_amount.parse_cn_amount_cents("壹万贰仟元伍角叁分")
// Some(1200053)  -- 12,000.53 元

let text = @cn_amount.format_cn_amount_cents(118000000L)
// Some("壹佰壹拾捌万元整")

let ok = @cn_amount.amounts_text_match(
  "1,064,600.00",
  "壹佰零陆万肆仟陆佰元整",
)
// true
```

## 招投标 / 合同大小写核对（推荐用类型化 API）

投标文件和合同里总价写两遍：阿拉伯数字 + 中文大写。两者不一致时
通常以大写为准，所以提交前必须核对。`cross_check` 把“差了多少钱”
和“哪一侧写错了”分开报告，`message()` 给出可直接展示给审核人
看的中文说明：

```moonbit
let result = @cn_amount.cross_check(
  "1,286,500.00",
  "壹佰贰拾捌万陆仟伍佰壹拾元整",
)
println(result.message())
// 大小写金额不一致：大写金额比数字金额多 10.00 元
```

完整可运行示例（含一致、不一致、大写写错、数字三位小数四种情况）：

```bash
moon run examples/bid_check
```

实际输出：

```text
1,286,500.00  vs  壹佰贰拾捌万陆仟伍佰元整
  -> 大小写金额一致
1,286,500.00  vs  壹佰贰拾捌万陆仟伍佰壹拾元整
  -> 大小写金额不一致：大写金额比数字金额多 10.00 元
100.00  vs  壹佰佰元整
  -> 大写金额无法解析：第3个字符处单位重复
12000.535  vs  壹万贰仟元伍角叁分
  -> 数字金额无法解析：第9个字符处角/分写法不正确
严格模式：壹佰零壹元整 写法规范
一百零一元 规范化为 壹佰零壹元整
```

## 严格模式与兼容模式

- `ParseMode::Strict`：只接受财务规范写法（壹贰叁、拾佰仟、必须有
  “元”、角/分/整规范形式、单位前必须有数字、零的位置合规）。
  适合校验正式文件里的大写金额是否规范。
- `ParseMode::Compatible`：兼容常见写法（一二两、任意空白、可省略
  “元”、“正”后缀、“拾万”）。适合解析用户手写输入。
- 两种模式都不会把非法金额“猜”成一个值：`万万`、`壹壹万`、`拾佰`
  一律报错，并带出错字符位置。

```moonbit
@cn_amount.validate_uppercase("壹佰零壹元整", Strict)   // Ok(())
@cn_amount.parse_uppercase("壹佰佰元整", Strict)
// Err(DuplicateUnit(2))，message() 为“第3个字符处单位重复”
@cn_amount.normalize_uppercase("一百零一元")           // Ok("壹佰零壹元整")
```

语法细则见 `docs/FINANCIAL_RULES.md`。

## 数字金额解析

`parse_decimal` / `parse_numeric_amount_cents` 接受 `1,064,600.00`、
`¥580000`、`12000.5元` 等写法；超过两位小数直接报错，绝不静默
四舍五入；溢出在乘加之前检测，不会溢出 `Int64` 后才发现。

## 错误处理

所有类型化 API 返回 `Result[_, AmountError]`。`AmountError` 区分
空输入、非法字符、数字重复、单位重复、单位顺序错误、零位置错误、
角/分错误、缺数字、多余内容、溢出、负数不支持，带 0 起字符位置；
`err.message()` 转成 1 起位置的中文说明，可直接进 UI 或日志。

## 运行测试

```bash
moon check --deny-warn   # 类型检查，零警告
moon test                # 33 个测试用例
moon run cmd/main        # 基础演示
moon run examples/bid_check  # 招投标核对示例
```
