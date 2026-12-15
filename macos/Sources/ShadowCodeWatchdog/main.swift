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
//     stopping anything the program left behind in its group.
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
while let first = arguments.first, first != "--" {
    arguments.removeFirst()
    switch first {
    case "--parent":
        guard let value = arguments.first, let pid = pid_t(value), pid > 1 else { fail("--parent needs a process id") }
        parent = pid; arguments.removeFirst()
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
_ = change(UInt(program), Int16(EVFILT_PROC), UInt32(NOTE_EXIT))
for sig in [SIGTERM, SIGINT, SIGHUP] { _ = change(UInt(sig), Int16(EVFILT_SIGNAL)) }

let group = program

/// Wait for the program to exit for at most `seconds`; its wait status when it did.
func reap(within seconds: Int) -> Int32? {
    var waited = 0
    while true {
        var code: Int32 = 0
        let result = waitpid(program, &code, WNOHANG)
        if result == program { return code }
        if result < 0 { return 0 }
        if waited >= seconds * 10 { return nil }
        usleep(100_000)
        waited += 1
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
        usleep(200_000)
        kill(-group, SIGKILL)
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
        // Leftovers of the program (its own children in its group) must not outlive it.
        kill(-group, SIGTERM)
        usleep(200_000)
        kill(-group, SIGKILL)
        let exited = (code & 0x7f) == 0
        exit(exited ? (code >> 8) & 0xff : 128 + (code & 0x7f))
    }
    // ShadowCode exited, or we were asked to stop.
    stopGroup()
}
