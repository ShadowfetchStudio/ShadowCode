use crate::{
    control::{Client, Endpoint, Server},
    paths::AppPaths,
    service::{Request, Service},
};
use anyhow::{bail, Result};
use serde_json::Value;
use std::{path::PathBuf, time::Duration};
pub struct Backend {
    local: Option<(Service, Option<Server>)>,
    client: Client,
    pub persistent: bool,
    pub parent: Option<u32>,
}
impl Backend {
    pub async fn open(
        paths: AppPaths,
        workspace: PathBuf,
        serving: bool,
        parent: Option<u32>,
    ) -> Result<Self> {
        Self::open_mode(
            paths,
            workspace,
            if serving { "server" } else { "command" },
            serving,
            parent,
        )
        .await
    }
    /// A short operation still attaches to a running engine. When it becomes
    /// the owner itself, serialize via the profile lock without advertising a
    /// socket that could disappear underneath the next command.
    pub(super) async fn open_one_shot(
        paths: AppPaths,
        workspace: PathBuf,
        parent: Option<u32>,
    ) -> Result<Self> {
        Self::open_mode(paths, workspace, "one-shot", false, parent).await
    }
    pub(crate) async fn open_tui(
        paths: AppPaths,
        workspace: PathBuf,
        parent: Option<u32>,
    ) -> Result<Self> {
        Self::open_mode(paths, workspace, "tui", false, parent).await
    }
    /// An editor's ACP connection: attach to a running desktop or server, or
    /// own the engine (and its local socket, so a desktop can attach) until
    /// the editor closes the connection.
    pub(crate) async fn open_acp(
        paths: AppPaths,
        workspace: PathBuf,
        parent: Option<u32>,
    ) -> Result<Self> {
        Self::open_mode(paths, workspace, "acp", false, parent).await
    }
    async fn open_mode(
        paths: AppPaths,
        workspace: PathBuf,
        mode: &str,
        require_owner: bool,
        parent: Option<u32>,
    ) -> Result<Self> {
        let endpoint = Endpoint::for_paths(&paths)?;
        let client = endpoint.client(workspace.clone(), None);
        // Typical one-shot commands finish in tens of milliseconds. Back off
        // promptly for short bursts, retaining the existing ~3s startup budget.
        let (attempts, mut delay_ms) = if mode == "one-shot" {
            (33, 10)
        } else {
            (30, 100)
        };
        for attempt in 0..attempts {
            // Only discovery is safe to repeat. A user request may already
            // have committed even if its connection closed before the reply.
            let owner = match discover_owner(&client, require_owner).await {
                Err(error)
                    if cfg!(all(target_os = "macos", target_arch = "aarch64"))
                        && discovery_disconnected(&error) =>
                {
                    None
                }
                result => result?,
            };
            if let Some(runtime) = owner {
                return Ok(Self {
                    local: None,
                    client,
                    persistent: runtime["persistent"] == true,
                    parent,
                });
            }
            match Service::open(paths.clone(), Some(workspace.clone())) {
                Ok(service) => {
                    let server = if mode == "one-shot" {
                        None
                    } else {
                        Some(Server::start_with_mode(service.clone(), mode)?)
                    };
                    return Ok(Self {
                        local: Some((service, server)),
                        client,
                        persistent: !matches!(mode, "command" | "one-shot"),
                        parent,
                    });
                }
                Err(error)
                    if attempt + 1 < attempts && error.to_string().contains("already running") =>
                {
                    tokio::time::sleep(Duration::from_millis(delay_ms)).await;
                    delay_ms = (delay_ms * 2).min(100);
                }
                Err(error) => return Err(error.context("Could not open the native engine")),
            }
        }
        bail!("The active engine has not opened its local connection; wait for startup or close the other version")
    }
    pub async fn dispatch(&self, request: Request) -> Result<Value> {
        match &self.local {
            Some((service, _)) => service.dispatch(request).await,
            None => self.client.dispatch(request).await,
        }
    }
    pub async fn close(&self) -> Result<()> {
        if let Some((service, server)) = &self.local {
            if let Some(server) = server {
                server.close();
                server.wait_closed().await;
            }
            service.engine.shutdown().await?;
        }
        Ok(())
    }
    pub async fn call(&self, method: &str, path: impl Into<String>, body: Value) -> Result<Value> {
        self.dispatch(Request {
            method: method.into(),
            path: path.into(),
            body,
        })
        .await
    }
    pub fn service(&self) -> Option<&Service> {
        self.local.as_ref().map(|(service, _)| service)
    }
    /// A connection whose requests are scoped to `workspace`.
    pub(crate) fn client_for(&self, workspace: PathBuf) -> Client {
        self.client.for_workspace(workspace)
    }
    pub(crate) async fn own_jobs(&self) -> Result<crate::control::OwnedJobs> {
        self.client.own_jobs().await
    }
}

async fn discover_owner(client: &Client, require_owner: bool) -> Result<Option<Value>> {
    if !client.available().await? {
        return Ok(None);
    }
    if require_owner {
        bail!("An engine already owns this profile; use its desktop or existing headless server");
    }
    let runtime = client
        .dispatch(Request {
            method: "GET".into(),
            path: "/api/runtime".into(),
            body: Value::Null,
        })
        .await?;
    Ok(Some(runtime))
}

fn discovery_disconnected(error: &anyhow::Error) -> bool {
    use std::io::ErrorKind;
    error.downcast_ref::<std::io::Error>().is_some_and(|io| {
        matches!(
            io.kind(),
            ErrorKind::NotFound
                | ErrorKind::ConnectionRefused
                | ErrorKind::ConnectionReset
                | ErrorKind::ConnectionAborted
                | ErrorKind::BrokenPipe
                | ErrorKind::UnexpectedEof
        )
    })
}

#[cfg(all(test, target_os = "macos", target_arch = "aarch64"))]
mod tests {
    use super::*;

    #[tokio::test]
    async fn short_lived_cli_owners_serialize_without_attaching_to_a_dying_socket() {
        let temp = tempfile::tempdir().unwrap();
        let project = temp.path().join("project");
        std::fs::create_dir(&project).unwrap();
        let paths = AppPaths::isolated(&temp.path().join("profile")).unwrap();
        let first = Backend::open_one_shot(paths.clone(), project.clone(), None)
            .await
            .unwrap();
        assert!(first.service().is_some());
        assert!(!first.client.available().await.unwrap());
        let second = tokio::spawn(Backend::open_one_shot(paths.clone(), project.clone(), None));
        tokio::time::sleep(Duration::from_millis(30)).await;
        assert!(!second.is_finished());
        first.close().await.unwrap();
        drop(first);
        let second = second.await.unwrap().unwrap();
        assert!(second.service().is_some());
        second.close().await.unwrap();
        drop(second);

        let server = Backend::open(paths.clone(), project.clone(), true, None)
            .await
            .unwrap();
        let attached = Backend::open_one_shot(paths, project, None).await.unwrap();
        assert!(attached.service().is_none() && attached.persistent);
        assert_eq!(
            attached
                .call("GET", "/api/version", Value::Null)
                .await
                .unwrap()["version"],
            crate::VERSION
        );
        attached.close().await.unwrap();
        server.close().await.unwrap();
    }

    #[test]
    fn discovery_retries_only_disconnected_transports() {
        use std::io::{Error, ErrorKind};
        for kind in [
            ErrorKind::UnexpectedEof,
            ErrorKind::BrokenPipe,
            ErrorKind::ConnectionReset,
        ] {
            assert!(discovery_disconnected(&Error::from(kind).into()));
        }
        assert!(!discovery_disconnected(
            &Error::from(ErrorKind::PermissionDenied).into()
        ));
        assert!(!discovery_disconnected(&anyhow::anyhow!(
            "Local engine protocol/profile mismatch"
        )));
    }
}
