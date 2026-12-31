//! Everything in Circuits that isn't a screen or a radio: the program a child builds, the runner that
//! plays it, and the commands sent to the controller.
//!
//! Nothing here reads a clock or talks to Bluetooth. The app passes in the time and what happened, and gets back
//! what to show, what to send and when to call again. Only AI help uses the network, in `provider.rs`.

mod ask;
mod guard;
mod outputs;
mod program;
#[cfg(test)]
mod promises;
mod protocol;
mod provider;
mod queue;
mod runner;
mod session;

pub use ask::{Answer, Asked, Helper, Sight, first_questions};
pub use outputs::{Level, Output, Outputs, Pair};
pub use program::{
    Block, Container, Program, ProgramError, Row, Step, change, insert, move_to, program_from_json,
    program_to_json, remove, rows,
};
pub use protocol::{Protocol, is_sc_controller};
pub use provider::{Provider, Setup, is_good_address};
pub use session::{Session, SessionError, Update};

uniffi::setup_scaffolding!();
