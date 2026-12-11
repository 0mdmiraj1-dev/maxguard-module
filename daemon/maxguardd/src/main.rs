//! MaxGuard root daemon.
//!
//! Phase 0: only `version` and `status`. The firewall, proxy and
//! keyword engines arrive in later phases.

use std::os::unix::fs::MetadataExt;
use std::path::Path;
use std::process::ExitCode;

const VERSION: &str = env!("CARGO_PKG_VERSION");
const DATA_DIR: &str = "/data/adb/maxguard";

#[derive(Debug, PartialEq, Eq)]
enum Command {
    Version,
    Status,
    Help,
    Unknown(String),
}

fn parse_args<I: IntoIterator<Item = String>>(args: I) -> Command {
    match args.into_iter().nth(1).as_deref() {
        None | Some("help") | Some("-h") | Some("--help") => Command::Help,
        Some("version") | Some("-V") | Some("--version") => Command::Version,
        Some("status") => Command::Status,
        Some(other) => Command::Unknown(other.to_string()),
    }
}

fn version_line() -> String {
    format!(
        "maxguardd {VERSION} ({}-{})",
        std::env::consts::OS,
        std::env::consts::ARCH
    )
}

/// UID of this process, read from /proc so no libc binding is needed.
fn current_uid() -> Option<u32> {
    std::fs::metadata("/proc/self").ok().map(|m| m.uid())
}

fn status() -> String {
    let uid = current_uid()
        .map(|u| u.to_string())
        .unwrap_or_else(|| "unknown".into());
    let data = if Path::new(DATA_DIR).is_dir() {
        "present"
    } else {
        "missing"
    };
    format!(
        "{}\nuid: {uid}\ndata dir {DATA_DIR}: {data}\nengines: none (phase 0)",
        version_line()
    )
}

const HELP: &str = "usage: maxguardd <command>\n\n  version   print the version\n  status    print daemon status\n  help      show this help";

fn main() -> ExitCode {
    match parse_args(std::env::args()) {
        Command::Version => println!("{}", version_line()),
        Command::Status => println!("{}", status()),
        Command::Help => println!("{HELP}"),
        Command::Unknown(c) => {
            eprintln!("unknown command: {c}\n\n{HELP}");
            return ExitCode::from(2);
        }
    }
    ExitCode::SUCCESS
}

#[cfg(test)]
mod tests {
    use super::*;

    fn argv(a: &[&str]) -> Vec<String> {
        std::iter::once("maxguardd")
            .chain(a.iter().copied())
            .map(String::from)
            .collect()
    }

    #[test]
    fn parses_commands() {
        assert_eq!(parse_args(argv(&[])), Command::Help);
        assert_eq!(parse_args(argv(&["version"])), Command::Version);
        assert_eq!(parse_args(argv(&["--version"])), Command::Version);
        assert_eq!(parse_args(argv(&["status"])), Command::Status);
        assert_eq!(
            parse_args(argv(&["boom"])),
            Command::Unknown("boom".into())
        );
    }

    #[test]
    fn version_line_has_version() {
        assert!(version_line().starts_with(&format!("maxguardd {VERSION} (")));
    }

    #[test]
    fn status_reports_phase() {
        assert!(status().contains("phase 0"));
    }
}
