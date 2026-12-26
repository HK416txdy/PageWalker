//! Assemble the timeline from ordered pages and their movement events.
use crate::inference::{self, Movement};
use crate::model::{Book, Page, Stop};
use crate::text;

/// Parse a single-viewpoint TXT story. Each page records the state at its end.
pub fn parse(input: &str) -> Book {
    let mut book = Book::default();
    text::for_each_page(input, |chapter, text| {
        let mut goal = book.pages.last().and_then(|p| p.goal.clone());
        for movement in inference::movements(text) {
            match movement {
                Movement::Plan { place } => goal = Some(place.to_owned()),
                Movement::Arrival { place, evidence } => {
                    if book.stops.last().is_none_or(|s| s.place != place) {
                        book.stops.push(Stop {
                            place: place.to_owned(),
                            page: book.pages.len(),
                            evidence: evidence.to_owned(),
                        });
                    }
                    // Even a repeated arrival resolves a pending plan.
                    goal = None;
                }
            }
        }
        book.pages.push(Page {
            chapter: chapter.to_owned(),
            text: text.to_owned(),
            visit: book.stops.len().checked_sub(1),
            goal,
        });
    });
    book
}
