//! TXT segmentation. Chapter titles and passages borrow the original input.
use regex::Regex;
use std::sync::LazyLock;

static CHAPTER: LazyLock<Regex> = LazyLock::new(|| {
    Regex::new(r"^(?:第[零〇一二两三四五六七八九十百千万0-9０-９]+[章节回卷幕]|(?i:chapter)\s+\d+)")
        .unwrap()
});

/// Keep headings with their first paragraph. Preserve a heading without a body
/// as its own page, including a trailing heading at the end of the book.
pub(crate) fn for_each_page(input: &str, mut emit: impl FnMut(&str, &str)) {
    let mut chapter = "正文";
    let mut pending = false;
    for line in input
        .trim_start_matches('\u{feff}')
        .split(['\r', '\n'])
        .map(str::trim)
        .filter(|s| !s.is_empty())
    {
        if line.chars().take(65).count() <= 64 && CHAPTER.is_match(line) {
            if pending {
                emit(chapter, chapter);
            }
            chapter = line;
            pending = true;
            continue;
        }
        pending = false;
        split_paragraph(line, |text| emit(chapter, text));
    }
    if pending {
        emit(chapter, chapter);
    }
}

/// Prefer a sentence boundary after 240 characters, with a hard limit of 800.
fn split_paragraph(line: &str, mut emit: impl FnMut(&str)) {
    let mut start = 0;
    let mut n = 0;
    for (i, ch) in line.char_indices() {
        n += 1;
        if (n >= 240 && matches!(ch, '。' | '！' | '？' | '.')) || n >= 800 {
            let end = i + ch.len_utf8();
            emit(&line[start..end]);
            start = end;
            n = 0;
        }
    }
    if !line[start..].trim().is_empty() {
        emit(&line[start..]);
    }
}
