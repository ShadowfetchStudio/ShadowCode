#![cfg_attr(not(unix), allow(unused))]
mod support;
use shadowcode_core::process::{run, ProcessSpec};
use std::time::{Duration, Instant};
use tokio_util::sync::CancellationToken;

async fn assert_process_stopped(pid: u32) {
    // The kernel can report the group leader before every descendant exits.
    tokio::time::timeout(Duration::from_secs(1), async {
        while support::running(pid) {
            tokio::time::sleep(Duration::from_millis(10)).await;
        }
    })
    .await
    .expect("Process remained alive after cancellation or timeout");
}

#[tokio::test]
async fn output_flood_is_bounded_without_pipe_deadlock() {
    let root = tempfile::tempdir().unwrap();
    let mut spec = ProcessSpec::shell(
        "yes output | head -c 8000000; yes error | head -c 8000000 >&2",
        root.path().into(),
        Duration::from_secs(10),
    );
    spec.output_limit = 8192;
    let result = run(spec, CancellationToken::new(), None).await.unwrap();
    assert!(result.ok);
    assert!(result.truncated);
    assert!(result.stdout.len() + result.stderr.len() <= 8192);
}

#[cfg(unix)]
#[tokio::test]
async fn timeout_kills_shell_and_grandchildren() {
    let root = tempfile::tempdir().unwrap();
    let spec = ProcessSpec::shell(
        "sleep 60 & echo $! > child.pid; wait",
        root.path().into(),
        Duration::from_millis(150),
    );
    let start = Instant::now();
    let result = run(spec, CancellationToken::new(), None).await.unwrap();
    assert!(result.timed_out);
    assert!(!result.ok);
    assert!(start.elapsed() < Duration::from_secs(3));
    let pid = std::fs::read_to_string(root.path().join("child.pid")).unwrap();
    assert_process_stopped(pid.trim().parse().unwrap()).await;
    assert!(start.elapsed() < Duration::from_secs(3));
}

#[tokio::test]
async fn cancellation_stops_active_execution_and_honors_pre_cancel() {
    let root = tempfile::tempdir().unwrap();
    let cancel = CancellationToken::new();
    let later = cancel.clone();
    tokio::spawn(async move {
        tokio::time::sleep(Duration::from_millis(100)).await;
        later.cancel();
    });
    let result = run(
        ProcessSpec::shell("sleep 60", root.path().into(), Duration::from_secs(30)),
        cancel.clone(),
        None,
    )
    .await
    .unwrap();
    assert!(result.cancelled);
    assert!(!result.ok);
    assert!(run(
        ProcessSpec::shell(
            "touch should-not-exist",
            root.path().into(),
            Duration::from_secs(1)
        ),
        cancel,
        None
    )
    .await
    .is_err());
    assert!(!root.path().join("should-not-exist").exists());
}

#[cfg(windows)]
#[test]
#[ignore = "child process for the execution-drop test"]
fn publish_native_pid_and_wait() {
    std::fs::write("shell.pid", std::process::id().to_string()).unwrap();
    std::thread::sleep(Duration::from_secs(60));
}

#[tokio::test]
async fn dropping_execution_does_not_leave_the_process_group_alive() {
    let root = tempfile::tempdir().unwrap();
    let path = root.path().to_path_buf();
    let timeout = Duration::from_secs(60);
    #[cfg(unix)]
    let spec = ProcessSpec::shell("echo $$ > shell.pid; sleep 60", path.clone(), timeout);
    // Run a native child so the PID can be probed without depending on a
    // shell's process table, startup time, or current-directory semantics.
    #[cfg(windows)]
    let spec = ProcessSpec {
        program: std::env::current_exe()
            .unwrap()
            .to_string_lossy()
            .into_owned(),
        args: vec![
            "--ignored".into(),
            "--exact".into(),
            "publish_native_pid_and_wait".into(),
        ],
        ..ProcessSpec::shell("", path.clone(), timeout)
    };
    let task = tokio::spawn(run(spec, CancellationToken::new(), None));
    let pid = tokio::time::timeout(Duration::from_secs(5), async {
        loop {
            if let Some(pid) = std::fs::read_to_string(path.join("shell.pid"))
                .ok()
                .and_then(|value| value.trim().parse::<u32>().ok())
                .filter(|pid| *pid > 0)
            {
                break pid;
            }
            tokio::time::sleep(Duration::from_millis(10)).await;
        }
    })
    .await
    .expect("Child did not publish its PID");
    assert!(support::running(pid), "Child never became observable");
    task.abort();
    let _ = task.await;
    assert_process_stopped(pid).await;
}

#[cfg(unix)]
#[tokio::test]
async fn a_detached_pipe_cannot_hang_completion() {
    let root = tempfile::tempdir().unwrap();
    // macOS has no setsid(1); its Perl calls setsid(2) the same way.
    let setsid = if cfg!(target_os = "macos") {
        "perl -MPOSIX -e 'POSIX::setsid(); exec @ARGV'"
    } else {
        "setsid"
    };
    let result = run(
        ProcessSpec::shell(
            // Exit only once the child has left the shell's process group
            // (it writes its pid after setsid); a fixed pause could end the
            // shell first on a slow runner, and the group kill took it too.
            &format!(
                "{setsid} sh -c 'echo $$ > escaped.pid; sleep 8' & \
                 while [ ! -s escaped.pid ]; do sleep .02; done; printf done"
            ),
            root.path().into(),
            Duration::from_secs(3),
        ),
        CancellationToken::new(),
        None,
    )
    .await
    .unwrap();
    if let Ok(pid) = std::fs::read_to_string(root.path().join("escaped.pid")) {
        let pid: i32 = pid.trim().parse().unwrap();
        unsafe {
            libc::kill(-pid, libc::SIGKILL);
        }
    }
    assert!(result.ok);
    assert!(result.truncated);
    assert!(result.stdout.contains("done"));
    assert!(result.duration_ms < 3000);
}

#[tokio::test]
async fn repeated_concurrent_commands_preserve_outputs() {
    let root = tempfile::tempdir().unwrap();
    let mut tasks = Vec::new();
    for index in 0..32 {
        let spec = ProcessSpec::shell(
            &format!("printf task-{index}"),
            root.path().into(),
            Duration::from_secs(3),
        );
        tasks.push((
            index,
            tokio::spawn(run(spec, CancellationToken::new(), None)),
        ));
    }
    for (index, task) in tasks {
        let result = task.await.unwrap().unwrap();
        assert!(result.ok);
        assert_eq!(result.stdout, format!("task-{index}"));
    }
}
