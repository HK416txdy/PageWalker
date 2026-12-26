//! Extract candidate movements in source order without modifying reading state.
mod rules;

pub(crate) enum Movement<'a> {
    Plan { place: &'a str },
    Arrival { place: &'a str, evidence: &'a str },
}

pub(crate) fn movements(text: &str) -> impl Iterator<Item = Movement<'_>> {
    text.split_inclusive(['。', '！', '？', '!', '?', '；', ';', '\n'])
        .filter(|sentence| !rules::ignore_sentence(sentence))
        .flat_map(|sentence| {
            // Intent carries over commas, but never across sentence boundaries.
            let mut planned = false;
            sentence
                .split(['，', ',', '。', '！', '!', '；', ';', '\n'])
                .filter_map(move |clause| {
                    planned |= rules::signals_intent(clause);
                    let place = rules::destination(clause)?;
                    Some(if planned {
                        Movement::Plan { place }
                    } else {
                        Movement::Arrival {
                            place,
                            evidence: sentence.trim(),
                        }
                    })
                })
        })
}
