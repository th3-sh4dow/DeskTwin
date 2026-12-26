/// Top-level destinations that any screen can ask the shell to open.
///
/// The shell decides whether a destination is a tab (wide layout) or a
/// full-screen subpage (compact Android layout).
enum AppDestination { files, remote, notes, pair, diagnostics, settings }
