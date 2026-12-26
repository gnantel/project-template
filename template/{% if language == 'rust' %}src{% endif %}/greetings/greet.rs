//! Builds greeting messages.

pub fn greet(name: &str) -> String {
    format!("Hello, {name}!")
}

#[cfg(test)]
#[path = "tests/greet.rs"]
mod tests;
