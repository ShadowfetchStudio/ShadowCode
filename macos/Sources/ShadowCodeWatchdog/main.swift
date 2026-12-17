// shadowcode-watchdog: runs one helper program and guarantees it never outlives ShadowCode.
//
//   shadowcode-watchdog --parent <pid> [--grace <seconds>] -- <program> [arguments...]
//
// ShadowCode starts every helper (the model server, agent runtimes) through this program,
// in a new process group. The watchdog
//   * starts <program> with the environment and standard streams it was given (no shell),
//   * watches ShadowCode (<pid>) with kqueue (EVFILT_PROC/NOTE_EXIT, no polling),
//   * on SIGTERM/SIGINT/SIGHUP or when ShadowCode exits, sends SIGTERM to the whole
//     process group, waits up to --grace seconds (default 5), then sends SIGKILL,
//   * exits with the program's exit status when the program ends on its own, after
//     stopping anything the program left behind in its group, even if it ended before the
//     watch on it was set (kqueue then refuses the watch, so it is reaped at once).
// macOS has no PR_SET_PDEATHSIG; this is the equivalent without polling.
import Darwin

func fail(_ message: String) -> Never {
    let text = "shadowcode-watchdog: \(message)\n"
    _ = text.withCString { write(2, $0, strlen($0)) }
    exit(125)
}

var arguments = Array(CommandLine.arguments.dropFirst())
var parent: pid_t = 0
var grace = 5
var testDelay: UInt32 = 0
while let first = arguments.first, first != "--" {
    arguments.removeFirst()
    switch first {
    case "--parent":
        guard let value = arguments.first, let pid = pid_t(value), pid > 1 else { fail("--parent needs a process id") }
        parent = pid; arguments.removeFirst()
    case "--test-delay-ms":
        // Tests only: pause between starting the program and watching it, so a quick program
        // ends first (the race that hung installs, KNOWN_ISSUES 50).
        guard let value = arguments.first, let ms = UInt32(value), ms <= 1_000 else { fail("--test-delay-ms needs 0-1000") }
        testDelay = ms; arguments.removeFirst()
    case "--grace":
        guard let value = arguments.first, let seconds = Int(value), (0...60).contains(seconds) else { fail("--grace needs 0-60") }
        grace = seconds; arguments.removeFirst()
    default:
        fail("unknown option \(first)")
    }
}
guard arguments.first == "--", arguments.count >= 2, parent > 1 else {
    fail("usage: shadowcode-watchdog --parent <pid> [--grace <seconds>] -- <program> [arguments...]")
}
arguments.removeFirst()
guard arguments[0].hasPrefix("/") else { fail("the program must be an absolute path") }

// Signals reach us through kqueue; ignoring them keeps a group-wide SIGTERM from killing
// the watchdog before it has cleaned up.
for sig in [SIGTERM, SIGINT, SIGHUP, SIGPIPE] { signal(sig, SIG_IGN) }

let queue = kqueue()
guard queue >= 0 else { fail("kqueue failed") }

func change(_ ident: UInt, _ filter: Int16, _ fflags: UInt32 = 0) -> Bool {
    var event = kevent(ident: ident, filter: filter, flags: UInt16(EV_ADD | EV_ONESHOT), fflags: fflags, data: 0, udata: nil)
    return kevent(queue, &event, 1, nil, 0, nil) == 0
}

// ShadowCode already gone: never start anything.
guard getppid() == parent, change(UInt(parent), Int16(EVFILT_PROC), UInt32(NOTE_EXIT)) else { exit(124) }
// Signals are watched before the program starts, so a stop request can't arrive unseen.
for sig in [SIGTERM, SIGINT, SIGHUP] { guard change(UInt(sig), Int16(EVFILT_SIGNAL)) else { fail("kqueue signal watch failed") } }

var attributes = posix_spawnattr_t(nil as OpaquePointer?)
posix_spawnattr_init(&attributes)
var defaults = sigset_t()
sigemptyset(&defaults)
for sig in [SIGTERM, SIGINT, SIGHUP, SIGPIPE] { sigaddset(&defaults, sig) }
var empty = sigset_t()
sigemptyset(&empty)
posix_spawnattr_setsigdefault(&attributes, &defaults)
posix_spawnattr_setsigmask(&attributes, &empty)
// The program leads its own process group, so the whole group can be stopped without
// signalling the watchdog itself.
posix_spawnattr_setpgroup(&attributes, 0)
posix_spawnattr_setflags(&attributes, Int16(POSIX_SPAWN_SETSIGDEF | POSIX_SPAWN_SETSIGMASK | POSIX_SPAWN_SETPGROUP))

var child: pid_t = 0
let argv: [UnsafeMutablePointer<CChar>?] = arguments.map { strdup($0) } + [nil]
let status = posix_spawn(&child, arguments[0], nil, &attributes, argv, environ)
posix_spawnattr_destroy(&attributes)
guard status == 0 else { fail("could not start \(arguments[0]): \(String(cString: strerror(status)))") }

let program = child
let graceSeconds = grace
let group = program

/// Uptime in nanoseconds, unaffected by clock changes.
func monotonicNanoseconds() -> UInt64 { clock_gettime_nsec_np(CLOCK_UPTIME_RAW) }

/// Whether anything is still running in the program's group.
func groupIsEmpty() -> Bool { kill(-group, 0) != 0 && errno == ESRCH }

/// After the program has ended: SIGTERM whatever it left behind in its group, give that up to
/// 200 ms to go and SIGKILL the rest. Returns as soon as the group is empty. A fixed 200 ms
/// sleep here used to add a fifth of a second to every agent session that closed.
func stopLeftovers() {
    guard !groupIsEmpty() else { return }
    kill(-group, SIGTERM)
    let deadline = monotonicNanoseconds() + 200_000_000
    while monotonicNanoseconds() < deadline {
        if groupIsEmpty() { return }
        usleep(10_000)
    }
    kill(-group, SIGKILL)
}

/// The program ended with wait status `code`: stop anything it left behind in its group
/// (its own children must not outlive it), then exit with its status.
func finish(_ code: Int32) -> Never {
    stopLeftovers()
    let exited = (code & 0x7f) == 0
    exit(exited ? (code >> 8) & 0xff : 128 + (code & 0x7f))
}

if testDelay > 0 { usleep(testDelay * 1_000) }
// Watch the program's exit. A program that already ended (a quick command such as `ditto`
// or `--version`) can't be watched: kqueue refuses with ESRCH and would never report it,
// and the watchdog used to wait forever. Reap it now instead; checking after the watch is
// set also covers an exit in between (then both report it, and the first one wins).
let watching = change(UInt(program), Int16(EVFILT_PROC), UInt32(NOTE_EXIT))
var early: Int32 = 0
if waitpid(program, &early, watching ? WNOHANG : 0) == program { finish(early) }

/// Wait for the program to exit for at most `seconds`; its wait status when it did.
func reap(within seconds: Int) -> Int32? {
    // Measured against the clock, not by counting sleeps: on a busy machine each 10 ms sleep
    // can last far longer, and a counted grace stretched past ShadowCode's own deadline.
    let deadline = monotonicNanoseconds() + UInt64(max(seconds, 0)) * 1_000_000_000
    while true {
        var code: Int32 = 0
        let result = waitpid(program, &code, WNOHANG)
        if result == program { return code }
        if result < 0 { return 0 }
        // 10 ms steps: a program that stops at once is noticed at once (100 ms steps
        // added up to a tenth of a second to every stop).
        if monotonicNanoseconds() >= deadline { return nil }
        usleep(10_000)
    }
}

func stopGroup() -> Never {
    // The program's group: the program and whatever it started.
    kill(-group, SIGTERM)
    if reap(within: graceSeconds) == nil {
        kill(-group, SIGKILL)
        _ = reap(within: 2)
    } else {
        // The program exited; anything it left behind in the group gets a short grace too.
        stopLeftovers()
    }
    exit(143)
}

while true {
    var event = kevent()
    let count = kevent(queue, nil, 0, &event, 1, nil)
    if count < 0 {
        if errno == EINTR { continue }
        stopGroup()
    }
    if count == 0 { continue }
    if event.filter == Int16(EVFILT_PROC), event.ident == UInt(program) {
        var code: Int32 = 0
        waitpid(program, &code, 0)
        finish(code)
    }
    // ShadowCode exited, or we were asked to stop.
    stopGroup()
}
