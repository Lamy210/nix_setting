const { invoke } = window.__TAURI__.core;
const { listen } = window.__TAURI__.event;

const $ = (id) => document.getElementById(id);

let setupStep = 0;
let appUpdaterEnabled = false;
let readyOperation = null;
let profileSetAllowed = false;
let profileClearAllowed = false;
let statusRequest = 0;
let dashboardRequest = 0;
let capabilityRequest = 0;
let profileRequest = 0;

function row(key, val) {
  return `<div class="row"><span class="key">${escapeHtml(key)}</span><span class="val">${escapeHtml(val)}</span></div>`;
}

function actionBtn(label, onClick) {
  const b = document.createElement("button");
  b.textContent = label;
  b.addEventListener("click", onClick);
  return b;
}

function errorBlock(msg) {
  return `<p class="err">${escapeHtml(msg)}</p>`;
}

// ---------- ready view ----------
async function refresh() {
  const request = ++statusRequest;
  try {
    const s = await invoke("get_status");
    if (request !== statusRequest) return null;
    $("host").textContent = s.host;
    $("profile").textContent = s.profile ?? "-";
    $("nix").textContent = s.tools.nix.available ? "yes" : "no";
    $("homebrew").textContent = s.tools.homebrew.available ? "yes" : "no";
    $("applied").textContent = s.state_error ? "(state unavailable)" : (s.applied_revision ?? "(never)");
    if (s.state_error) {
      $("output").textContent = `state error: ${s.state_error}`;
    }
    // managed source では flake.lock 更新 (アップグレード) は core が
    // fail-closed で拒否するためボタンを隠す (checkout 表現では表示のまま)
    const upgradeBtn = $("upgrade");
    if (upgradeBtn) upgradeBtn.hidden = Boolean(s.managed_source);
    return s;
  } catch (e) {
    if (request !== statusRequest) return null;
    $("output").textContent = `get_status エラー: ${e}`;
    return null;
  }
}

// ---------- dashboard (v2 §28: Installed / Available) ----------
async function refreshDashboard() {
  const request = ++dashboardRequest;
  // An older dashboard may already be waiting on a child IPC call.
  // Invalidate those responses when a newer dashboard refresh starts.
  ++capabilityRequest;
  ++profileRequest;
  try {
    const d = await invoke("get_dashboard");
    if (request !== dashboardRequest) return;
    $("dash-installed").textContent = `v${d.installed.version}`;
    $("dash-profile").textContent = d.installed.profile ?? "-";
    $("dash-channel").textContent = d.installed.channel;
    if (d.available) {
      $("dash-available").textContent =
        `v${d.available.version} (${d.available.channel}) [${d.available.systems.join(", ")}]`;
    } else {
      $("dash-available").textContent =
        `取得できません (${d.available_error ?? "理由不明"})`;
    }
    const note = $("dash-update");
    const hasUpdate = Boolean(d.update_available && d.available);
    note.textContent = !d.available
      ? "更新情報を確認できません"
      : hasUpdate
        ? `新しいリリース v${d.available.version} があります — GitHub Releases / install.sh で更新できます`
        : "現在のチャンネルに新しいリリースはありません";
    note.classList.toggle("update-available", hasUpdate);
    // GUI 自己更新 Step 1 (Option B(1)): available が解決されているときだけ
    // Releases 誘導 button を出す (click → open_release で既定 browser が開く)
    const linkBtn = $("dash-release-link");
    if (linkBtn) {
      const show = Boolean(d.update_available && d.available);
      linkBtn.hidden = !show;
      if (show) linkBtn.dataset.version = d.available.version;
      else delete linkBtn.dataset.version;
    }
  } catch (e) {
    if (request !== dashboardRequest) return;
    $("dash-installed").textContent = "-";
    $("dash-profile").textContent = "-";
    $("dash-channel").textContent = "-";
    $("dash-available").textContent = `取得エラー: ${e}`;
    const note = $("dash-update");
    note.textContent = "更新情報を確認できません";
    note.classList.remove("update-available");
    const linkBtn = $("dash-release-link");
    if (linkBtn) {
      linkBtn.hidden = true;
      delete linkBtn.dataset.version;
    }
  }
  await refreshAppUpdaterCapability();
  if (request !== dashboardRequest) return;
  await refreshProfileSelect();
}

async function refreshAppUpdaterCapability() {
  const btn = $("app-update-check");
  const status = $("app-update-status");
  if (!btn || !status) return;

  const request = ++capabilityRequest;
  try {
    const capability = await invoke("get_app_updater_capability");
    if (request !== capabilityRequest) return;
    appUpdaterEnabled = Boolean(capability.enabled);
    btn.hidden = !appUpdaterEnabled;
    if (readyOperation !== "アプリ更新") status.textContent = "";
    btn.title = appUpdaterEnabled ? "署名済みアプリ更新を確認" : capability.reason ?? "";
  } catch (e) {
    if (request !== capabilityRequest) return;
    appUpdaterEnabled = false;
    btn.hidden = true;
    if (readyOperation !== "アプリ更新") status.textContent = "";
  }
}

async function checkAndInstallAppUpdate() {
  const btn = $("app-update-check");
  const status = $("app-update-status");
  if (!btn || !status || !appUpdaterEnabled) return;

  if (!beginReadyOperation("アプリ更新")) return;
  status.textContent = "アプリ更新を確認しています...";
  try {
    const update = await invoke("fetch_app_update");
    if (!update) {
      status.textContent = "SchneeForge.app は最新です";
      return;
    }

    const notes = update.notes ? `\n\n${update.notes}` : "";
    const proceed = confirm(
      `SchneeForge.app を v${update.currentVersion} から v${update.version} へ更新しますか?${notes}`
    );
    if (!proceed) {
      status.textContent = `v${update.version} の更新をキャンセルしました`;
      return;
    }

    let unlisten = null;
    try {
      unlisten = await listen("app-update-progress", (e) => {
        const p = e.payload || {};
        if (p.phase === "downloading") {
          const total = p.contentLength
            ? ` / ${p.contentLength} bytes`
            : "";
          status.textContent = `更新をダウンロード中: ${p.downloaded ?? 0}${total}`;
        } else if (p.phase === "downloaded") {
          status.textContent = "署名検証済み更新をインストールしています...";
        } else if (p.phase === "installed") {
          status.textContent = "更新をインストールしました";
        }
      });
    } catch (_) {
      // progress listener が使えなくても署名検証/install自体は継続する
    }

    let result;
    try {
      result = await invoke("install_app_update");
    } finally {
      if (unlisten) unlisten();
    }
    if (!result.success) {
      throw new Error(result.output || "app update failed");
    }

    status.textContent = result.output;
    $("output").textContent =
      `${result.output}\n\n問題がある場合は GitHub Releases からDMGを手動取得できます。`;
    if (confirm("更新を反映するため SchneeForge を再起動しますか?")) {
      await invoke("restart_app");
    }
  } catch (e) {
    status.textContent = `自動更新に失敗しました: ${e}`;
    $("output").textContent =
      `自動更新に失敗しました: ${e}\nGitHub Releases から手動更新できます。`;
    // Releases link は既存 Dashboard state の fallback としてそのまま維持する。
  } finally {
    endReadyOperation();
  }
}

// ---------- Releases 誘導 (GUI 自己更新 Step 1 / Option B(1)) ----------
// available release の page を既定 browser で開く。GUI 本体 (.app) の
// 自動更新は行わない (Step 2 は別 change で検討中)
async function openReleasePage() {
  const btn = $("dash-release-link");
  const version = btn && btn.dataset.version;
  if (!version || readyOperation !== null) return;
  try {
    const r = await invoke("open_release", { version });
    $("output").textContent = r.success
      ? r.output
      : `Releases page を開けませんでした: ${r.output}`;
  } catch (e) {
    $("output").textContent = `Releases page を開けませんでした: ${e}`;
  }
}

// ---------- profile 切替 (v2 §17 follow-up) ----------
function setProfileNote(msg) {
  $("profile-note").textContent = msg;
}

async function refreshProfileSelect() {
  const sel = $("dash-profile-select");
  const request = ++profileRequest;
  try {
    const p = await invoke("get_profiles");
    if (request !== profileRequest) return;
    sel.innerHTML = "";
    for (const name of p.available) {
      const opt = document.createElement("option");
      opt.value = name;
      opt.textContent = name === p.default ? `${name} (既定)` : name;
      sel.appendChild(opt);
    }
    sel.value = p.selected ?? p.default ?? "";
    profileSetAllowed = p.available.length > 0;
    profileClearAllowed = Boolean(p.selected);
    updateReadyControls();
    setProfileNote(p.selected ? "選択は次回の「適用」から反映されます" : "");
  } catch (e) {
    if (request !== profileRequest) return;
    sel.innerHTML = "";
    profileSetAllowed = false;
    profileClearAllowed = false;
    updateReadyControls();
    setProfileNote(`切替は使用できません (${e})`);
  }
}

async function switchProfile() {
  const name = $("dash-profile-select").value;
  if (!name || !profileSetAllowed || !beginReadyOperation("profile 切替")) return;
  try {
    const r = await invoke("set_profile", { name });
    if (r.success) {
      setProfileNote(`profile を ${name} へ変更しました — 次回の「適用」から反映されます`);
      await refresh();
      await refreshDashboard();
    } else {
      setProfileNote(`error: ${r.output}`);
    }
  } catch (e) {
    setProfileNote(`error: ${e}`);
  } finally {
    endReadyOperation();
  }
}

async function clearProfile() {
  if (!profileClearAllowed || !beginReadyOperation("profile 解除")) return;
  try {
    const r = await invoke("clear_profile");
    if (r.success) {
      setProfileNote("manifest の既定へ戻しました — 次回の「適用」から反映されます");
      await refresh();
      await refreshDashboard();
    } else {
      setProfileNote(`error: ${r.output}`);
    }
  } catch (e) {
    setProfileNote(`error: ${e}`);
  } finally {
    endReadyOperation();
  }
}

function updateReadyControls() {
  const busy = readyOperation !== null;
  for (const id of ["refresh", "scan", "plan", "apply", "rollback", "upgrade", "update", "verify", "nix-uninstall", "app-update-check", "dash-release-link"]) {
    $(id).disabled = busy;
  }
  $("dash-profile-select").disabled = busy || !profileSetAllowed;
  $("profile-set").disabled = busy || !profileSetAllowed;
  $("profile-clear").disabled = busy || !profileClearAllowed;
}

function beginReadyOperation(label) {
  if (readyOperation !== null) return false;
  readyOperation = label;
  updateReadyControls();
  setRunning(label, true);
  return true;
}

function endReadyOperation() {
  readyOperation = null;
  setRunning("", false);
  updateReadyControls();
}

function setRunning(label, active) {
  const bar = $("running");
  bar.classList.toggle("active", active);
  if (active) {
    $("running-text").textContent = `${label} を実行中... (nix ビルドには数分かかります)`;
  }
}

async function run(fn, buttonId, label, refreshDashboardAfter = false) {
  const btn = $(buttonId);
  if (!btn) {
    $("output").textContent = `ボタンが見つかりません: ${buttonId}`;
    return undefined;
  }
  if (!beginReadyOperation(label)) return undefined;
  $("output").textContent = `${label} を実行中...`;
  let result;
  try {
    const r = await fn();
    if (r.success) {
      $("output").textContent = r.output || "(完了)";
    } else {
      $("output").textContent = `${label} 失敗: ${r.output}`;
    }
    result = r;
  } catch (e) {
    $("output").textContent = `${label} エラー: ${e}`;
  } finally {
    try {
      await refresh();
      if (refreshDashboardAfter && result?.success === true) await refreshDashboard();
    } finally {
      endReadyOperation();
    }
  }
  return result;
}

// ---------- setup wizard ----------
function showSetup() {
  setupStep = 0;
  $("ready-view").classList.add("hidden");
  $("setup-view").classList.remove("hidden");
  renderStep();
}

function showReady() {
  $("setup-view").classList.add("hidden");
  $("ready-view").classList.remove("hidden");
  refresh();
  refreshDashboard();
}

function next() {
  setupStep++;
  renderStep();
}

function renderStep() {
  const box = $("setup-step");
  const actions = $("setup-actions");
  box.innerHTML = "";
  actions.innerHTML = "";
  switch (setupStep) {
    case 0: stepPrereq(box, actions); break;
    case 1: stepRepo(box, actions); break;
    case 2: stepUser(box, actions); break;
    case 3: stepPlan(box, actions); break;
    case 4: stepConfirm(box, actions); break;
    case 5: stepApply(box, actions); break;
    case 6: stepVerify(box, actions); break;
  }
}

async function stepPrereq(box, actions) {
  box.textContent = "前提条件を確認しています...";
  let status = null;
  try {
    status = await invoke("get_status");
  } catch (_) {}
  let pre;
  try {
    pre = await invoke("run_preflight");
  } catch (e) {
    box.innerHTML = errorBlock(`前提条件の確認に失敗しました: ${e}`);
    actions.innerHTML = "";
    actions.appendChild(actionBtn("再確認", () => renderStep()));
    return;
  }
  const nixOk = pre.nix_installed;
  const gitOk = pre.git_installed;
  const flakesOk = pre.flakes_enabled;
  // NixStatus 分類 (Missing / Healthy / Degraded / Broken)。nix_health が
  // binary 単位の検知なのに対し、marker / receipt / ownership を組合せた
  // install 状態。get_status 失敗時は未取得として表示しない
  const nixStatus = status && status.nix_status ? status.nix_status.status : null;
  const nixNextAction = status && status.nix_status ? status.nix_status.next_action : null;
  box.innerHTML =
    row("host", status ? status.host : "-") +
    row("platform", status ? `${status.platform}/${status.architecture}` : "-") +
    row("Nix", nixOk ? "OK" : "NG") +
    row("Nix status", nixStatus ?? "-") +
    row("Git", gitOk ? "OK" : "NG") +
    row("flakes", flakesOk ? "OK" : "NG");
  if (nixOk && gitOk && flakesOk) {
    if (nixStatus === "Degraded" || nixStatus === "Broken") {
      // wizard は install 案内だけで済ませず、修復 / 手動調査の案内を出す。
      // repair は非破壊の状態を含むため確認なしで実行できる (破壊操作は
      // stale ownership record の削除のみで、内容は CLI 側が案内する)
      box.innerHTML += errorBlock(
        `Nix の状態は ${nixStatus} です: ${nixNextAction}`
      );
      actions.appendChild(
        actionBtn("修復を試みる", () => stepNixRepair(box, actions))
      );
    }
    actions.appendChild(actionBtn("次へ", next));
  } else if (!nixOk) {
    // Managed Nix を SchneeForge 自身で install する (ownership 管理下)。
    // legacy な curl | sh は ownership record が残らず uninstall 対称性が
    // 崩れるため案内しない
    const statusNote =
      nixStatus && nixStatus !== "Missing"
        ? ` 現在の状態は ${nixStatus} です — まず修復が必要です: ${nixNextAction}`
        : "";
    if (nixStatus && nixStatus !== "Missing") {
      // Missing 以外 (Broken 等) は GUI install を offering しない
      box.innerHTML += errorBlock(
        "Nix が未導入です。" + statusNote
      );
      actions.appendChild(actionBtn("再確認", () => renderStep()));
    } else {
      box.innerHTML += errorBlock(
        "Nix が未導入です。SchneeForge の Managed Nix で導入できます。" + statusNote
      );
      // Managed Nix 導入は repo clone を前提としない (escalated CLI sidecar は
      // embedded manifest で動作するため、fresh machine でもそのまま導入できる)
      actions.appendChild(actionBtn("SchneeForge で導入", () => stepNixInstall(box, actions)));
      // escalation helper が使えない環境向けの fallback 案内
      box.innerHTML +=
        '<p class="note">ターミナルから <code>sudo schneeforge nix install</code> でも導入できます</p>';
      actions.appendChild(actionBtn("再確認", () => renderStep()));
    }
  } else {
    box.innerHTML += errorBlock(
      !gitOk
        ? "Git が見つかりません。Xcode Command Line Tools をインストールしてください: xcode-select --install"
        : "flakes が無効です。Nix 設定に experimental-features = nix-command flakes を追加してください。"
    );
    actions.appendChild(actionBtn("再確認", () => renderStep()));
  }
}

// Managed Nix install flow (D8 の GUI 版: plan preview → 最終確認 → install)
async function stepNixInstall(box, actions) {
  box.textContent = "Managed Nix の plan を生成しています... (download / verify を含みます)";
  actions.innerHTML = "";
  let plan;
  try {
    plan = await invoke("nix_prepare_plan");
  } catch (e) {
    box.innerHTML = errorBlock(`plan 生成に失敗しました: ${e}`) +
      cliFallbackNote();
    actions.appendChild(actionBtn("再試行", () => stepNixInstall(box, actions)));
    return;
  }
  if (!plan.success) {
    box.innerHTML = errorBlock(`plan 生成に失敗しました: ${plan.output}`) +
      cliFallbackNote();
    actions.appendChild(actionBtn("再試行", () => stepNixInstall(box, actions)));
    return;
  }

  // detailed plan 表示 (D8: この確認が GUI 側の確認 gate)
  box.innerHTML =
    "<p>以下の内容で Nix を導入します (detailed plan):</p>" +
    "<pre>" + escapeHtml(plan.output) + "</pre>" +
    "<p>続行しますか? 管理者権限の確認が表示される場合があります。</p>";
  actions.innerHTML = "";
  actions.appendChild(
    actionBtn("導入する", async () => {
      box.innerHTML =
        '<p id="nix-install-phase">Managed Nix を導入しています...</p>' +
        '<pre id="nix-install-log" class="nix-log"></pre>';
      actions.innerHTML = "";
      // backend の stderr JSON Lines を event で受け、phase + 直近 log を随時表示
      let unlisten = null;
      try {
        unlisten = await listen("nix-install-progress", (e) => {
          const phaseEl = document.getElementById("nix-install-phase");
          const logEl = document.getElementById("nix-install-log");
          const { phase, message } = e.payload || {};
          if (phaseEl && phase) {
            phaseEl.textContent = `Managed Nix を導入しています... (${phase})`;
          }
          if (logEl && message) {
            logEl.textContent = tailLines(logEl.textContent + message + "\n", 10);
          }
        });
      } catch (_) {
        // event listener が取得できない環境でも install 自体は続行 (表示は完了後一括)
      }
      let r;
      try {
        r = await invoke("nix_install_escalated");
      } catch (e) {
        if (unlisten) unlisten();
        box.innerHTML = errorBlock(`導入に失敗しました: ${e}`) + cliFallbackNote();
        actions.appendChild(actionBtn("再試行", () => stepNixInstall(box, actions)));
        return;
      }
      if (unlisten) unlisten();
      if (r.success) {
        box.innerHTML =
          "<p>Managed Nix の導入が完了しました。</p><pre>" +
          escapeHtml(tailLines(r.output, 30)) +
          "</pre>";
        actions.innerHTML = "";
        actions.appendChild(actionBtn("前提確認へ戻る", () => renderStep()));
      } else {
        box.innerHTML = errorBlock(r.output) + cliFallbackNote();
        actions.innerHTML = "";
        actions.appendChild(actionBtn("再試行", () => stepNixInstall(box, actions)));
      }
    })
  );
  actions.appendChild(actionBtn("キャンセル", () => renderStep()));
}

function cliFallbackNote() {
  return '<p class="note">ターミナルから <code>sudo schneeforge nix install</code> でも導入できます</p>';
}

// Nix repair flow: NixStatus 分類に基づく修復 (Broken は stale record 削除、
// Degraded は uninstall / 手動手順の案内)。実行は昇格された CLI sidecar。
async function stepNixRepair(box, actions) {
  box.textContent = "Nix の状態を修復しています... (schneeforge nix repair)";
  actions.innerHTML = "";
  let r;
  try {
    r = await invoke("nix_repair_escalated");
  } catch (e) {
    box.innerHTML = errorBlock(`修復の実行に失敗しました: ${e}`) +
      '<p class="note">ターミナルから <code>sudo schneeforge nix repair</code> でも実行できます</p>';
    actions.appendChild(actionBtn("再試行", () => stepNixRepair(box, actions)));
    actions.appendChild(actionBtn("前提確認へ戻る", () => renderStep()));
    return;
  }
  if (r.success) {
    box.innerHTML =
      "<p>修復コマンドが完了しました。結果:</p><pre>" +
      escapeHtml(tailLines(r.output, 30)) +
      "</pre>";
  } else {
    box.innerHTML = errorBlock(r.output) +
      '<p class="note">ターミナルから <code>sudo schneeforge nix repair</code> でも実行できます</p>';
  }
  actions.innerHTML = "";
  actions.appendChild(actionBtn("前提確認へ戻る (状態を再確認)", () => renderStep()));
}

function escapeHtml(s) {
  return String(s)
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}

function tailLines(s, n) {
  const lines = String(s).split("\n");
  return lines.slice(Math.max(0, lines.length - n)).join("\n");
}

// source 選択 step (旧 stepRepo)。managed source (clone 不要) を既定に、
// git clone は fork / 開発者向けの選択肢として提供する。既存 checkout が
// ある場合は「そのまま使う」を既定にする
async function stepRepo(box, actions) {
  const DEFAULT_REPO_URL = "https://github.com/Lamy210/nix_setting.git";
  const escapedDefault = DEFAULT_REPO_URL
    .replace(/&/g, "&amp;")
    .replace(/"/g, "&quot;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;");
  let repoExists = false;
  try {
    const status = await invoke("get_status");
    if (!status || typeof status.repo_exists !== "boolean" || status.state_error) {
      throw new Error(status?.state_error || "構成ソースの状態が不明です");
    }
    repoExists = status.repo_exists;
  } catch (e) {
    box.innerHTML = errorBlock(`構成ソースの確認に失敗しました: ${e}`);
    actions.innerHTML = "";
    actions.appendChild(actionBtn("再試行", () => renderStep()));
    return;
  }
  box.innerHTML =
    "<p>configuration source を選択してください。</p>" +
    (repoExists
      ? '<label><input type="radio" name="source-mode" value="current" checked />' +
        " 登録済みの repository checkout を使う</label><br />"
      : "") +
    '<label><input type="radio" name="source-mode" value="managed"' +
    (repoExists ? "" : " checked") +
    " /> managed source (推奨 — clone 不要。channel stable の最新 release)</label><br />" +
    '<label><input type="radio" name="source-mode" value="clone" />' +
    " git clone (fork / 開発者向け)</label>" +
    '<div id="clone-fields" class="hidden">' +
    '<p>repository の URL を確認してください。空のままなら既定 (upstream) を使います。</p>' +
    '<input id="repo-url" type="text" value="' + escapedDefault + '" /></div>';
  box.querySelectorAll('input[name="source-mode"]').forEach((r) => {
    r.addEventListener("change", () => {
      const mode = box.querySelector('input[name="source-mode"]:checked').value;
      $("clone-fields").classList.toggle("hidden", mode !== "clone");
    });
  });
  let inFlight = false;
  const proceed = actionBtn("次へ", async () => {
    if (inFlight) return;
    const mode = box.querySelector('input[name="source-mode"]:checked')?.value;
    if (mode === "current" && repoExists) {
      inFlight = true;
      next();
      return;
    }
    if (mode !== "clone" && mode !== "managed") {
      return;
    }
    const url = mode === "clone" ? $("repo-url").value.trim() : "";
    inFlight = true;
    proceed.disabled = true;
    actions.innerHTML = "";
    const label = mode === "clone" ? "clone" : "managed source の初期化";
    box.textContent = mode === "clone"
      ? (url ? `cloning ${url}...` : "cloning (default repository)...")
      : "managed source を解決しています... (channel stable の最新 tag)";
    try {
      const r = mode === "clone"
        ? await invoke("run_clone_repo", { url })
        : await invoke("run_source_init", {});
      if (r?.success !== true) throw new Error(r?.output || "処理結果が不正です");
      next();
    } catch (e) {
      box.innerHTML = errorBlock(`${label} 失敗: ${e}`);
      actions.innerHTML = "";
      actions.appendChild(actionBtn("再試行", () => renderStep()));
    }
  });
  actions.appendChild(proceed);
}

async function stepUser(box, actions) {
  box.textContent = "machine 情報を検出中...";
  let r = null;
  try {
    r = await invoke("machine_facts");
  } catch (e) {
    r = { success: false, output: String(e) };
  }
  if (!r.success) {
    box.innerHTML = errorBlock(
      `machine 情報を検出できませんでした: ${r.output}`
    );
    actions.innerHTML = "";
    actions.appendChild(actionBtn("再検出", () => renderStep()));
    return;
  }
  const display = r.output
    .replace(/&/g, "&amp;")
    .replace(/"/g, "&quot;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;");
  // v2: machine 情報は自動検出のみ。repo へ書き込まない (machine input は
  // apply 時に state dir へ生成される)
  box.innerHTML =
    "<p>machine 情報を検出しました:</p>" +
    `<pre>${display}</pre>` +
    "<p>この内容で proceed します (repo は書き換えられません)。</p>";
  actions.appendChild(actionBtn("次へ", next));
}

function stepPlan(box, actions) {
  box.textContent = "dry-run でプランを確認できます。";
  actions.appendChild(
    actionBtn("プラン実行", async () => {
      box.textContent = "プラン実行中...";
      actions.innerHTML = "";
      try {
        const r = await invoke("run_plan");
        if (!r.success) throw new Error(r.output || "plan failed");
        box.innerHTML = "<p>プラン結果:</p><pre>" + escapeHtml(r.output || "(空)") + "</pre>";
        actions.appendChild(actionBtn("次へ", next));
      } catch (e) {
        box.innerHTML = errorBlock(`プラン失敗: ${e}`);
        actions.appendChild(actionBtn("再試行", () => renderStep()));
      }
    })
  );
}

function stepConfirm(box, actions) {
  box.innerHTML =
    "<p>適用の準備ができました。適用はマシンの設定を変更します。</p>" +
    "<p>続行しますか？</p>";
  actions.appendChild(actionBtn("適用する", next));
  actions.appendChild(actionBtn("キャンセル", showReady));
}

async function stepApply(box, actions) {
  box.textContent = "適用中... (nix ビルドには数分かかります)";
  actions.innerHTML = "";
  try {
    const r = await invoke("run_apply");
    if (!r.success) throw new Error(r.output || "apply failed");
    box.innerHTML = "<p>適用が完了しました。</p>";
    actions.appendChild(actionBtn("検証へ", next));
  } catch (e) {
    box.innerHTML = errorBlock(`適用に失敗しました: ${e}`);
    actions.appendChild(actionBtn("再試行", () => renderStep()));
  }
}

async function stepVerify(box, actions) {
  box.textContent = "検証中...";
  actions.innerHTML = "";
  try {
    const report = await invoke("run_verify");
    if (!report || !Array.isArray(report.checks) || report.checks.length === 0) {
      throw new Error("検証結果が空、または不正です");
    }
    const rows = report.checks.map((c) => row(c?.name ?? "不明な検査", c?.ok === true ? "OK" : "NG")).join("");
    const failed = report.checks.filter((c) => c?.ok !== true).length;
    box.innerHTML = "<p>検証結果:</p>" + rows +
      `<p>${failed === 0 ? "すべて OK" : `${failed} 件 NG`}</p>`;
    if (failed === 0) {
      actions.appendChild(actionBtn("完了", showReady));
    } else {
      actions.appendChild(actionBtn("再試行", () => renderStep()));
    }
  } catch (e) {
    box.innerHTML = errorBlock(`検証に失敗しました: ${e}`);
    actions.appendChild(actionBtn("再試行", () => renderStep()));
  }
}

// ---------- boot ----------
async function boot() {
  const s = await refresh();
  // setup は「source が未初期化」(checkout 無し かつ managed source 無し) の
  // 場合のみ表示する。managed source だけで初期化済みの machine (repo 無し) は
  // main UI へ直接進む
  if (s && s.state_error) {
    // Corrupt/unreadable state is not an uninitialized machine. Keep setup from
    // overwriting semantic state and surface the backend error in the ready view.
    showReady();
  } else if (s && !s.repo_exists && !s.managed_source) {
    showSetup();
  } else {
    showReady();
  }
}

$("refresh").addEventListener("click", () => {
  if (readyOperation !== null) return;
  refresh();
  refreshDashboard();
});
$("scan").addEventListener("click", () => run(() => invoke("run_scan"), "scan", "スキャン"));
$("plan").addEventListener("click", () => run(() => invoke("run_plan"), "plan", "プラン"));
$("apply").addEventListener("click", () => run(() => invoke("run_apply"), "apply", "適用"));
$("rollback").addEventListener("click", () => run(() => invoke("run_rollback"), "rollback", "ロールバック"));
$("upgrade").addEventListener("click", () => run(() => invoke("run_upgrade"), "upgrade", "アップグレード"));
$("update").addEventListener("click", async () => {
  // configuration source の更新 (v2 主操作)。state の source が書き換わる
  // ため成功時は dashboard も再取得する
  await run(() => invoke("run_update"), "update", "ソース更新", true);
});
$("verify").addEventListener("click", verify);
$("nix-uninstall").addEventListener("click", nixUninstall);
$("dash-release-link").addEventListener("click", openReleasePage);
$("app-update-check").addEventListener("click", checkAndInstallAppUpdate);
$("profile-set").addEventListener("click", switchProfile);
$("profile-clear").addEventListener("click", clearProfile);

async function verify() {
  const btn = $("verify");
  if (!btn) {
    $("output").textContent = "検証ボタンが見つかりません";
    return;
  }
  if (!beginReadyOperation("検証")) return;
  $("output").textContent = "検証中...";
  try {
    const report = await invoke("run_verify");
    if (!report || !Array.isArray(report.checks) || report.checks.length === 0) {
      throw new Error("検証結果が空、または不正です");
    }
    const rows = report.checks
      .map((c) => `${c?.ok === true ? "✅" : "❌"} ${c?.name ?? "不明な検査"}`)
      .join("\n");
    const failed = report.checks.filter((c) => c?.ok !== true).length;
    $("output").textContent = `検証結果:\n${rows}\n\n${
      failed === 0 ? "すべて OK" : `${failed} 件 NG`
    }`;
  } catch (e) {
    $("output").textContent = `検証エラー: ${e}`;
  } finally {
    endReadyOperation();
  }
}

// Managed Nix の削除 (破壊的操作)。確認 dialog を経てのみ実行する。
// ownership record が無い環境では CLI 側が fail-closed で拒否する
// (--force は GUI からは渡さない)。
async function nixUninstall() {
  if (readyOperation !== null) return;
  const ok = confirm(
    "SchneeForge の管理する Nix (/nix 配下) を削除します。\n" +
      "適用済みの環境も失われます。本当に削除しますか?"
  );
  if (!ok) return;
  await run(
    () => invoke("nix_uninstall_escalated"),
    "nix-uninstall",
    "Nix 削除"
  );
}

updateReadyControls();
boot();
