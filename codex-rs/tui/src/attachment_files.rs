//! Stores TUI attachments on the app-server host so later turns can reference them.

use crate::app_server_session::AppServerSession;
use anyhow::Context;
use anyhow::Result;
use codex_app_server_client::AppServerPath;
use codex_app_server_client::AppServerRequestHandle;
use uuid::Uuid;

pub(crate) const ATTACHMENT_DIR: &str = "attachments";

pub(crate) async fn create_attachment_dir(
    app_server: &mut AppServerSession,
    codex_home: Option<&AppServerPath>,
) -> Result<AppServerPath> {
    let codex_home =
        codex_home.context("App server did not report $CODEX_HOME; cannot create attachment")?;
    let path = codex_home
        .join(ATTACHMENT_DIR)
        .join(Uuid::new_v4().to_string());
    app_server
        .file_system()
        .fs_create_directory_all_path(&path)
        .await
        .map_err(|err| anyhow::anyhow!("{err}"))
        .with_context(|| format!("Could not create attachment directory {path}"))?;
    // fork: attachments (pasted images, plans, goal objectives) are
    // owner-only content; the directory RPC creates them at default
    // permissions. Harden only when the app-server runs in this process:
    // for remote or cloud hosts the path is server-side, so a local chmod
    // would be a no-op at best, or hit an unrelated local file at worst.
    // Those hosts keep their own permissions (documented residual).
    // Best effort. See HARDENING.md §3 (P3).
    #[cfg(unix)]
    if matches!(
        app_server.request_handle(),
        AppServerRequestHandle::InProcess(_)
    ) {
        use std::os::unix::fs::PermissionsExt;
        let _ = std::fs::set_permissions(
            std::path::Path::new(path.as_str()),
            std::fs::Permissions::from_mode(0o700),
        );
    }
    Ok(path)
}

pub(crate) async fn write_attachment(
    app_server: &mut AppServerSession,
    path: AppServerPath,
    bytes: Vec<u8>,
) -> Result<()> {
    app_server
        .file_system()
        .fs_write_file_path(&path, bytes)
        .await
        .map_err(|err| anyhow::anyhow!("{err}"))
        .with_context(|| format!("Could not write attachment {path}"))?;
    // fork: the fs/writeFile RPC creates files at default permissions;
    // harden the attachment to owner-only. Only when the app-server runs in
    // this process (local filesystem): for remote or cloud hosts the path is
    // server-side, so a local chmod would be a no-op at best, or hit an
    // unrelated local file at worst. Those hosts keep their own permissions
    // (documented residual). Best effort. See HARDENING.md §3 (P3).
    #[cfg(unix)]
    if matches!(
        app_server.request_handle(),
        AppServerRequestHandle::InProcess(_)
    ) {
        use std::os::unix::fs::PermissionsExt;
        let _ = std::fs::set_permissions(
            std::path::Path::new(path.as_str()),
            std::fs::Permissions::from_mode(0o600),
        );
    }
    Ok(())
}

pub(crate) async fn write_approved_plan(
    app_server: &mut AppServerSession,
    codex_home: Option<&AppServerPath>,
    plan: String,
) -> Result<AppServerPath> {
    let dir = create_attachment_dir(app_server, codex_home).await?;
    let path = dir.join("approved-plan.md");
    if let Err(err) = write_attachment(app_server, path.clone(), plan.into_bytes()).await {
        let _ = app_server.file_system().fs_remove_path(&dir).await;
        return Err(err);
    }
    Ok(path)
}
