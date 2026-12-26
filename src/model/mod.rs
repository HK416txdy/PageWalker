//! Serializable reading state shared by the CLI and Flutter.
use serde::Serialize;

#[derive(Serialize, Debug, Clone)]
pub struct Stop {
    pub place: String,
    pub page: usize,
    pub evidence: String,
}

#[derive(Serialize, Default, Debug)]
pub struct Page {
    pub chapter: String,
    pub text: String,
    pub visit: Option<usize>,
    pub goal: Option<String>,
}

#[derive(Serialize, Default, Debug)]
pub struct Book {
    pub pages: Vec<Page>,
    pub stops: Vec<Stop>,
}
