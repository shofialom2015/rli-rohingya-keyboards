//! Basic arithmetic for the suggestion bar: when the text before the cursor
//! ends with an expression such as `4+5=`, the result is offered.
//!
//! Numbers may be written with Western digits (0-9) or Rohingya digits
//! (U+10D30 to U+10D39); the result uses the digits of the first number.
//! Operators: + - − × * ÷ /, with × and ÷ before + and −. Decimals use ".".
//! Nothing is offered for a division by zero, a single number, or more than
//! 64 characters of expression.

const MAX_LEN: usize = 64;

#[derive(Clone, Copy, PartialEq)]
enum Op {
    Add,
    Sub,
    Mul,
    Div,
}

fn digit(c: char) -> Option<(u32, bool)> {
    if c.is_ascii_digit() {
        return Some((c as u32 - '0' as u32, false));
    }
    if ('\u{10D30}'..='\u{10D39}').contains(&c) {
        return Some((c as u32 - 0x10D30, true));
    }
    None
}

fn op(c: char) -> Option<Op> {
    match c {
        '+' => Some(Op::Add),
        '-' | '\u{2212}' => Some(Op::Sub),
        '*' | '\u{00D7}' | 'x' | 'X' => Some(Op::Mul),
        '/' | '\u{00F7}' => Some(Op::Div),
        _ => None,
    }
}

/// The result to offer, or None.
pub fn result(before: &str) -> Option<String> {
    let t = before.trim_end_matches(' ');
    let t = t.strip_suffix('=')?;
    let chars: Vec<char> = t.chars().collect();
    // Walk back over the expression: digits, dots, operators and spaces.
    let mut start = chars.len();
    while start > 0 {
        let c = chars[start - 1];
        if digit(c).is_some() || c == '.' || c == ' ' || (op(c).is_some() && c != 'x' && c != 'X') {
            start -= 1;
        } else {
            break;
        }
    }
    let expr: Vec<char> = chars[start..].iter().copied().filter(|&c| c != ' ').collect();
    if expr.is_empty() || expr.len() > MAX_LEN {
        return None;
    }
    let mut nums: Vec<f64> = Vec::new();
    let mut ops: Vec<Op> = Vec::new();
    let mut rohingya: Option<bool> = None;
    let mut i = 0;
    while i < expr.len() {
        // A number, with an optional minus sign at the very start.
        let mut s = String::new();
        if nums.is_empty() && i == 0 && (expr[i] == '-' || expr[i] == '\u{2212}') {
            s.push('-');
            i += 1;
        }
        let mut seen = false;
        while i < expr.len() {
            if let Some((d, r)) = digit(expr[i]) {
                if rohingya.is_none() {
                    rohingya = Some(r);
                }
                s.push(char::from_digit(d, 10)?);
                seen = true;
            } else if expr[i] == '.' {
                s.push('.');
            } else {
                break;
            }
            i += 1;
        }
        if !seen {
            return None;
        }
        nums.push(s.parse::<f64>().ok()?);
        if i < expr.len() {
            ops.push(op(expr[i])?);
            i += 1;
            if i == expr.len() {
                return None;
            }
        }
    }
    if ops.is_empty() {
        return None;
    }
    // × and ÷ first.
    let mut n2 = vec![nums[0]];
    let mut o2 = Vec::new();
    for (k, &o) in ops.iter().enumerate() {
        let b = nums[k + 1];
        match o {
            Op::Mul => {
                let a = n2.pop()?;
                n2.push(a * b);
            }
            Op::Div => {
                if b == 0.0 {
                    return None;
                }
                let a = n2.pop()?;
                n2.push(a / b);
            }
            _ => {
                o2.push(o);
                n2.push(b);
            }
        }
    }
    let mut v = n2[0];
    for (k, &o) in o2.iter().enumerate() {
        if o == Op::Add {
            v += n2[k + 1];
        } else {
            v -= n2[k + 1];
        }
    }
    if !v.is_finite() || v.abs() >= 1e15 {
        return None;
    }
    let mut s = if (v - v.round()).abs() < 1e-9 {
        format!("{}", v.round() as i64)
    } else {
        let t = format!("{:.6}", v);
        t.trim_end_matches('0').trim_end_matches('.').to_string()
    };
    if s == "-0" {
        s = "0".into();
    }
    if rohingya == Some(true) {
        s = s
            .chars()
            .map(
                |c| if c.is_ascii_digit() { char::from_u32(0x10D30 + (c as u32 - '0' as u32)).unwrap_or(c) } else { c },
            )
            .collect();
    }
    Some(s)
}

#[cfg(test)]
mod tests {
    use super::result;
    #[test]
    fn basic() {
        assert_eq!(result("4+5=").as_deref(), Some("9"));
        assert_eq!(result("I paid 12 × 3 =").as_deref(), Some("36"));
        assert_eq!(result("2+3×4=").as_deref(), Some("14"));
        assert_eq!(result("10÷4=").as_deref(), Some("2.5"));
        assert_eq!(result("1/3=").as_deref(), Some("0.333333"));
        assert_eq!(result("7-10=").as_deref(), Some("-3"));
        assert_eq!(result("-2*3=").as_deref(), Some("-6"));
        assert_eq!(result("\u{10D34}+\u{10D35}=").as_deref(), Some("\u{10D39}"));
        assert_eq!(result("\u{10D31}\u{10D32}×\u{10D32}=").as_deref(), Some("\u{10D32}\u{10D34}"));
        assert_eq!(result("5/0="), None);
        assert_eq!(result("5="), None);
        assert_eq!(result("4+="), None);
        assert_eq!(result("4+5"), None);
        assert_eq!(result("a=b"), None);
    }
}
