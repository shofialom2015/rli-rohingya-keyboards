//! Rohingya Script keyboard engine.
//!
//! Designed by Shofi Alom.
//!
//! This crate is the single place where the typing rules live. The Android
//! and iPhone keyboards are thin shells around it. It is pure logic:
//! it never opens a file, never uses the network, never stores what is
//! typed, and contains no `unsafe` code.
//!
//! The host gives the engine the text just before the cursor and the key
//! that was pressed. The engine answers with an [`Edit`]: how many
//! characters to remove before the cursor and what to insert.
#![forbid(unsafe_code)]
#![deny(missing_docs)]

pub mod calc;
pub mod chars;
pub mod cursor;
pub mod layout;
pub mod rules;
pub mod suggest;

pub use rules::{delete_len, put, why, Block, Edit, Field};
pub use suggest::Suggester;
