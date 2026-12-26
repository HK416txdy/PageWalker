//! Chinese motion phrases and exclusions for the local rule-based extractor.
use regex::Regex;
use std::sync::LazyLock;

static MOTION: LazyLock<Regex> = LazyLock::new(|| {
    Regex::new(r"(抵达|来到|到达|走进|进入|赶到|回到|踏上|走到|前往|去往|动身去|准备去|打算去|计划去|想去)了?([\p{Han}A-Za-z0-9·]{1,16})$").unwrap()
});
const IGNORE: &[&str] = &[
    "回忆",
    "想起",
    "梦",
    "仿佛",
    "听说",
    "据说",
    "传言",
    "假如",
    "如果",
    "要是",
    "曾经",
    "那年",
    "去年",
    "当年",
    "没有",
    "并未",
    "还没",
    "未曾",
    "并非",
    "从未",
    "没能",
    "不曾",
    "尚未",
    "无法",
    "别去",
    "不会",
    "不去",
    "未抵达",
    "没到",
    "没去",
    "未能",
    "未到",
    "不打算",
    "不准备",
    "不想",
    "不再",
    "不能",
    "不敢",
    "不要",
    "没走",
    "没来",
    "没进",
    "没回",
    "没抵达",
];
const INTENT: &[&str] = &[
    "准备",
    "打算",
    "前往",
    "去往",
    "动身去",
    "想去",
    "计划",
    "明天",
    "明日",
    "将要",
    "即将",
    "决定",
    "希望",
];

pub(super) fn ignore_sentence(sentence: &str) -> bool {
    IGNORE.iter().any(|s| sentence.contains(s)) || sentence.contains(['?', '？', '“', '「', '"'])
}

pub(super) fn signals_intent(clause: &str) -> bool {
    INTENT.iter().any(|s| clause.contains(s))
}

pub(super) fn destination(clause: &str) -> Option<&str> {
    let clause = clause.trim();
    let captures = MOTION.captures(clause)?;
    let before = &clause[..captures.get(1)?.start()];
    if before.ends_with(['未', '不', '没', '别', '勿']) {
        return None;
    }
    let place = captures.get(2)?.as_str();
    if matches!(
        place,
        "一半"
            | "这里"
            | "那里"
            | "现在"
            | "最后"
            | "一半时"
            | "尽头时"
            | "这一步"
            | "哪儿"
            | "哪里"
    ) || place.starts_with(['了', '的'])
        || place.chars().count() > 12
    {
        return None;
    }
    Some(place)
}
