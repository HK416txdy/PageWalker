use std::{
    env, fs,
    io::{self, Write},
};

fn main() -> io::Result<()> {
    let text = match env::args_os().nth(1) {
        Some(path) => fs::read_to_string(path)?,
        None => include_str!("../app/assets/story.txt").to_owned(),
    };
    let book = pagewalker_core::parse(&text);
    serde_json::to_writer_pretty(io::stdout().lock(), &book)?;
    writeln!(io::stdout())
}
