import 'dart:convert';

/// Generates the self-contained offline mobile HTML page served by the
/// temporary LAN import server.
///
/// The page uses zero external resources (no CDN scripts, styles, or fonts) so
/// it loads instantaneously on isolated LANs, and automatically follows the
/// phone browser's language (`zh-CN`, `zh-TW`, `en`, `ja`) with a fallback to
/// [defaultZh] and an in-page language switcher.
String buildLanImportPage({required String token, required bool defaultZh}) {
  final encodedToken = jsonEncode(token);
  final fallbackLang = defaultZh ? 'zh-CN' : 'en';
  final htmlLang = defaultZh ? 'zh-CN' : 'en';
  return _lanImportPageTemplate
      .replaceAll('__HTML_LANG__', htmlLang)
      .replaceAll('__TOKEN__', encodedToken)
      .replaceAll('__FALLBACK_LANG__', fallbackLang);
}

const _lanImportPageTemplate = r'''<!DOCTYPE html>
<html lang="__HTML_LANG__">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">
<title>Gizlet Live</title>
<style>
  :root {
    --bg: #0a0d16;
    --surface: #141a29;
    --raised: #1d2539;
    --outline: #2a3350;
    --text: #f3f5fb;
    --muted: #8c95ad;
    --accent: #6c8cff;
    --accent-alt: #b45cff;
    --live: #ff4d61;
    --success: #3ddc97;
  }
  * { box-sizing: border-box; }
  html, body {
    margin: 0;
    padding: 0;
    background: var(--bg);
    color: var(--text);
    font-family: -apple-system, BlinkMacSystemFont, "SF Pro Text", "PingFang SC", "Noto Sans CJK SC", "Hiragino Sans", "Segoe UI", Roboto, sans-serif;
    -webkit-font-smoothing: antialiased;
  }
  body {
    min-height: 100dvh;
    background: radial-gradient(circle at 12% 0%, rgba(108, 140, 255, 0.16), var(--bg) 52%);
    padding: 16px 14px calc(24px + env(safe-area-inset-bottom));
  }
  .shell {
    max-width: 520px;
    margin: 0 auto;
  }
  .top {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 10px;
    margin-bottom: 14px;
  }
  .brand {
    display: flex;
    align-items: center;
    gap: 9px;
  }
  .logo {
    width: 30px;
    height: 30px;
    border-radius: 9px;
    background: linear-gradient(135deg, var(--accent), var(--accent-alt));
    display: inline-flex;
    align-items: center;
    justify-content: center;
    font-weight: 800;
    font-size: 14px;
    color: #fff;
    flex-shrink: 0;
  }
  .title {
    font-size: 17px;
    font-weight: 800;
    letter-spacing: -0.02em;
  }
  .sub {
    font-size: 11.5px;
    color: var(--muted);
    margin-top: 1px;
  }
  .langs {
    display: flex;
    gap: 3px;
    background: var(--surface);
    border: 1px solid var(--outline);
    border-radius: 10px;
    padding: 3px;
  }
  .lang {
    border: 0;
    background: transparent;
    color: var(--muted);
    font-size: 11.5px;
    font-weight: 700;
    padding: 5px 7px;
    border-radius: 7px;
    cursor: pointer;
  }
  .lang.active {
    background: var(--accent);
    color: #fff;
  }
  .status-bar {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 8px;
    background: var(--surface);
    border: 1px solid var(--outline);
    border-radius: 12px;
    padding: 9px 12px;
    margin-bottom: 14px;
    font-size: 12.5px;
    color: var(--muted);
  }
  .dot {
    display: inline-block;
    width: 8px;
    height: 8px;
    border-radius: 99px;
    background: var(--success);
    margin-right: 6px;
  }
  .dot.off { background: var(--live); }
  .card {
    background: var(--surface);
    border: 1px solid var(--outline);
    border-radius: 16px;
    padding: 15px;
    margin-bottom: 14px;
  }
  .tabs {
    display: grid;
    grid-template-columns: 1fr 1fr;
    gap: 6px;
    background: var(--bg);
    border: 1px solid var(--outline);
    border-radius: 12px;
    padding: 4px;
    margin-bottom: 14px;
  }
  .tab {
    border: 0;
    background: transparent;
    color: var(--muted);
    font-size: 13.5px;
    font-weight: 700;
    padding: 9px 6px;
    border-radius: 9px;
    cursor: pointer;
  }
  .tab.active {
    background: var(--raised);
    color: #fff;
  }
  .field { margin-bottom: 12px; }
  label {
    display: block;
    font-size: 12px;
    font-weight: 700;
    color: var(--muted);
    margin-bottom: 5px;
  }
  input[type="url"], input[type="text"], textarea {
    width: 100%;
    background: var(--bg);
    border: 1.5px solid var(--outline);
    border-radius: 11px;
    color: var(--text);
    font-size: 16px;
    padding: 10px 12px;
    outline: none;
    font-family: inherit;
  }
  input:focus, textarea:focus { border-color: var(--accent); }
  textarea {
    min-height: 138px;
    resize: vertical;
    font-family: ui-monospace, SFMono-Regular, Menlo, Consolas, monospace;
    font-size: 13.5px;
    line-height: 1.45;
  }
  .file-row {
    display: flex;
    align-items: center;
    gap: 8px;
    margin-bottom: 8px;
  }
  .file-btn {
    display: inline-flex;
    align-items: center;
    gap: 6px;
    background: var(--raised);
    border: 1px solid var(--outline);
    color: var(--text);
    border-radius: 10px;
    padding: 8px 12px;
    font-size: 13px;
    font-weight: 700;
    cursor: pointer;
  }
  .file-name {
    font-size: 12px;
    color: var(--muted);
    overflow: hidden;
    text-overflow: ellipsis;
    white-space: nowrap;
  }
  .segs {
    display: grid;
    grid-template-columns: repeat(3, 1fr);
    gap: 6px;
  }
  .segs.two { grid-template-columns: 1fr 1fr; }
  .seg {
    border: 1.5px solid var(--outline);
    background: var(--bg);
    color: var(--muted);
    border-radius: 10px;
    padding: 9px 6px;
    font-size: 13px;
    font-weight: 700;
    cursor: pointer;
  }
  .seg.active {
    background: rgba(108, 140, 255, 0.24);
    border-color: var(--accent);
    color: #fff;
  }
  .submit {
    width: 100%;
    border: 0;
    border-radius: 12px;
    padding: 12px;
    font-size: 15px;
    font-weight: 800;
    color: #fff;
    background: linear-gradient(135deg, var(--accent), var(--accent-alt));
    cursor: pointer;
    margin-top: 4px;
  }
  .submit:disabled { opacity: 0.55; cursor: default; }
  .msg {
    display: none;
    margin-top: 12px;
    border-radius: 10px;
    padding: 10px 12px;
    font-size: 13px;
    font-weight: 600;
    line-height: 1.4;
  }
  .msg.ok {
    display: block;
    background: rgba(61, 220, 151, 0.14);
    border: 1px solid rgba(61, 220, 151, 0.45);
    color: var(--success);
  }
  .msg.err {
    display: block;
    background: rgba(255, 77, 97, 0.14);
    border: 1px solid rgba(255, 77, 97, 0.45);
    color: #ff8b99;
  }
  .log-title {
    font-size: 12px;
    font-weight: 700;
    color: var(--muted);
    margin-bottom: 8px;
  }
  .log-list {
    margin: 0;
    padding: 0;
    list-style: none;
    display: flex;
    flex-direction: column;
    gap: 6px;
  }
  .log-item {
    background: var(--bg);
    border: 1px solid var(--outline);
    border-radius: 9px;
    padding: 8px 10px;
    font-size: 12.5px;
    color: var(--text);
  }
  .hidden { display: none !important; }
</style>
</head>
<body>
<div class="shell">
  <div class="top">
    <div class="brand">
      <div class="logo">GL</div>
      <div>
        <div class="title">Gizlet Live</div>
        <div class="sub" id="tSub"></div>
      </div>
    </div>
    <div class="langs" id="langBar">
      <button type="button" class="lang" data-lang="zh-CN">简</button>
      <button type="button" class="lang" data-lang="zh-TW">繁</button>
      <button type="button" class="lang" data-lang="en">EN</button>
      <button type="button" class="lang" data-lang="ja">日</button>
    </div>
  </div>

  <div class="status-bar">
    <span><span class="dot" id="connDot"></span><span id="connText"></span></span>
    <span id="countsText"></span>
  </div>

  <div class="card">
    <div class="tabs">
      <button type="button" class="tab active" id="tabSingle" data-tab="single"></button>
      <button type="button" class="tab" id="tabM3u" data-tab="m3u"></button>
    </div>

    <form id="singleForm">
      <div class="field">
        <label for="streamUrl" id="lUrl"></label>
        <input id="streamUrl" type="url" inputmode="url" autocomplete="off" autocapitalize="off" spellcheck="false" placeholder="https://example.com/live.m3u8" required>
      </div>
      <div class="field">
        <label for="streamName" id="lName"></label>
        <input id="streamName" type="text" autocomplete="off">
      </div>
      <div class="field">
        <label id="lKind"></label>
        <div class="segs" id="singleKind">
          <button type="button" class="seg active" data-kind="auto" id="kAuto"></button>
          <button type="button" class="seg" data-kind="tv" id="kTv"></button>
          <button type="button" class="seg" data-kind="radio" id="kRadio"></button>
        </div>
      </div>
      <button type="submit" class="submit" id="btnAdd"></button>
    </form>

    <form id="m3uForm" class="hidden">
      <div class="field">
        <label for="m3uText" id="lM3u"></label>
        <div class="file-row">
          <label class="file-btn" for="m3uFile" id="btnFile"></label>
          <input id="m3uFile" type="file" accept=".m3u,.m3u8,.txt,audio/x-mpegurl,application/vnd.apple.mpegurl" class="hidden">
          <span class="file-name" id="fileName"></span>
        </div>
        <textarea id="m3uText" spellcheck="false" placeholder="#EXTM3U&#10;#EXTINF:-1,Channel&#10;https://example.com/live.m3u8"></textarea>
      </div>
      <div class="field">
        <label id="lFallback"></label>
        <div class="segs two" id="m3uFallback">
          <button type="button" class="seg active" data-kind="tv" id="fTv"></button>
          <button type="button" class="seg" data-kind="radio" id="fRadio"></button>
        </div>
      </div>
      <button type="submit" class="submit" id="btnImport"></button>
    </form>

    <div class="msg" id="feedback"></div>
  </div>

  <div class="card hidden" id="logCard">
    <div class="log-title" id="tLog"></div>
    <ul class="log-list" id="logList"></ul>
  </div>
</div>

<script>
(function () {
  var TOKEN = __TOKEN__;
  var FALLBACK_LANG = '__FALLBACK_LANG__';
  var MAX_BYTES = 2 * 1024 * 1024;

  var I18N = {
    'zh-CN': {
      sub: '局域网添加直播源',
      connected: '已连接掌机',
      disconnected: '掌机已关闭扫码页，请重新打开二维码',
      counts: function (tv, radio) { return '电视 ' + tv + ' · 电台 ' + radio; },
      tabSingle: '单条直播流',
      tabM3u: 'M3U 播放列表',
      url: '直播流地址（HLS / MP3 / AAC）',
      name: '频道名称（留空则使用域名）',
      namePh: '例如：CCTV-1',
      kind: '分类',
      auto: '自动识别',
      tv: '电视',
      radio: '电台',
      add: '添加到掌机',
      m3u: '粘贴 M3U 列表或每行一条直播地址',
      pickFile: '选择 .m3u / .m3u8 文件',
      fallback: '未标记条目的默认分类',
      imp: '导入到掌机',
      sending: '正在发送…',
      log: '本次已同步',
      added: function (name, kind) { return '已添加「' + name + '」（' + kind + '）'; },
      nothing: '没有发现新频道（可能已存在或无有效地址）',
      imported: function (s) {
        var added = s.addedTv + s.addedRadio;
        var moved = s.movedToTv + s.movedToRadio;
        if (added === 0 && moved === 0) return I18N['zh-CN'].nothing;
        var parts = [];
        if (s.addedTv > 0) parts.push('新增电视 ' + s.addedTv);
        if (s.addedRadio > 0) parts.push('新增电台 ' + s.addedRadio);
        if (s.movedToTv > 0) parts.push('移至电视 ' + s.movedToTv);
        if (s.movedToRadio > 0) parts.push('移至电台 ' + s.movedToRadio);
        return '已同步：' + parts.join(' · ');
      },
      err: {
        invalid_url: '请输入 http:// 或 https:// 开头的有效直播流地址',
        duplicate: '这个直播流地址已经在列表里了',
        empty_playlist: '请先粘贴 M3U 内容或选择播放列表文件',
        payload_too_large: '内容超过 2 MB 上限，请拆分后导入',
        network: '无法连接掌机，请确认扫码窗口仍打开且在同一 Wi-Fi 下',
        unknown: '发送失败，请重试'
      }
    },
    'zh-TW': {
      sub: '區域網路新增直播來源',
      connected: '已連線至掌機',
      disconnected: '掌機已關閉掃碼頁，請重新開啟 QR Code',
      counts: function (tv, radio) { return '電視 ' + tv + ' · 電台 ' + radio; },
      tabSingle: '單條直播串流',
      tabM3u: 'M3U 播放清單',
      url: '直播串流網址（HLS / MP3 / AAC）',
      name: '頻道名稱（留空則使用網域）',
      namePh: '例如：公視直播',
      kind: '分類',
      auto: '自動辨識',
      tv: '電視',
      radio: '電台',
      add: '新增到掌機',
      m3u: '貼上 M3U 清單或每行一條串流網址',
      pickFile: '選擇 .m3u / .m3u8 檔案',
      fallback: '未標記項目的預設分類',
      imp: '匯入到掌機',
      sending: '傳送中…',
      log: '本次已同步',
      added: function (name, kind) { return '已新增「' + name + '」（' + kind + '）'; },
      nothing: '沒有發現新頻道（可能已存在或無有效網址）',
      imported: function (s) {
        var added = s.addedTv + s.addedRadio;
        var moved = s.movedToTv + s.movedToRadio;
        if (added === 0 && moved === 0) return I18N['zh-TW'].nothing;
        var parts = [];
        if (s.addedTv > 0) parts.push('新增電視 ' + s.addedTv);
        if (s.addedRadio > 0) parts.push('新增電台 ' + s.addedRadio);
        if (s.movedToTv > 0) parts.push('移至電視 ' + s.movedToTv);
        if (s.movedToRadio > 0) parts.push('移至電台 ' + s.movedToRadio);
        return '已同步：' + parts.join(' · ');
      },
      err: {
        invalid_url: '請輸入 http:// 或 https:// 開頭的有效直播網址',
        duplicate: '這個直播網址已經在清單裡了',
        empty_playlist: '請先貼上 M3U 內容或選擇播放清單檔案',
        payload_too_large: '內容超過 2 MB 上限，請拆分後匯入',
        network: '無法連線掌機，請確認掃碼視窗仍開啟且在同一 Wi-Fi 下',
        unknown: '傳送失敗，請重試'
      }
    },
    'en': {
      sub: 'Add live streams over LAN',
      connected: 'Connected to handheld',
      disconnected: 'QR screen closed on handheld — reopen to continue',
      counts: function (tv, radio) { return tv + ' TV · ' + radio + ' Radio'; },
      tabSingle: 'Single stream',
      tabM3u: 'M3U playlist',
      url: 'Stream URL (HLS / MP3 / AAC)',
      name: 'Channel name (defaults to host)',
      namePh: 'e.g. News Live',
      kind: 'Category',
      auto: 'Auto',
      tv: 'TV',
      radio: 'Radio',
      add: 'Add to handheld',
      m3u: 'Paste an M3U playlist or one stream URL per line',
      pickFile: 'Choose .m3u / .m3u8 file',
      fallback: 'Default category for untagged entries',
      imp: 'Import playlist',
      sending: 'Sending…',
      log: 'Synced in this session',
      added: function (name, kind) { return 'Added “' + name + '” (' + kind + ')'; },
      nothing: 'No new channels found (already listed or no valid URLs)',
      imported: function (s) {
        var added = s.addedTv + s.addedRadio;
        var moved = s.movedToTv + s.movedToRadio;
        if (added === 0 && moved === 0) return I18N.en.nothing;
        var parts = [];
        if (s.addedTv > 0) parts.push('+' + s.addedTv + ' TV');
        if (s.addedRadio > 0) parts.push('+' + s.addedRadio + ' Radio');
        if (s.movedToTv > 0) parts.push(s.movedToTv + ' moved to TV');
        if (s.movedToRadio > 0) parts.push(s.movedToRadio + ' moved to Radio');
        return 'Synced: ' + parts.join(' · ');
      },
      err: {
        invalid_url: 'Enter a valid http:// or https:// stream URL',
        duplicate: 'That stream URL is already listed',
        empty_playlist: 'Paste an M3U playlist or choose a file first',
        payload_too_large: 'Playlist exceeds the 2 MB limit',
        network: 'Could not reach the handheld — keep the QR screen open on the same Wi-Fi',
        unknown: 'Request failed, please try again'
      }
    },
    'ja': {
      sub: 'LAN経由でライブ配信を追加',
      connected: '本体に接続済み',
      disconnected: '本体のQR画面が閉じられました。再度開いてください',
      counts: function (tv, radio) { return 'テレビ ' + tv + ' · ラジオ ' + radio; },
      tabSingle: '単一ストリーム',
      tabM3u: 'M3U リスト',
      url: 'ストリーム URL（HLS / MP3 / AAC）',
      name: 'チャンネル名（空欄ならホスト名）',
      namePh: '例：ニュースライブ',
      kind: 'カテゴリ',
      auto: '自動判定',
      tv: 'テレビ',
      radio: 'ラジオ',
      add: '本体へ追加',
      m3u: 'M3U リストまたは 1 行ごとの URL を貼り付け',
      pickFile: '.m3u / .m3u8 ファイルを選択',
      fallback: '未指定項目のデフォルト分類',
      imp: 'リストを取り込む',
      sending: '送信中…',
      log: '送信履歴',
      added: function (name, kind) { return '「' + name + '」（' + kind + '）を追加しました'; },
      nothing: '新しいチャンネルはありませんでした',
      imported: function (s) {
        var added = s.addedTv + s.addedRadio;
        var moved = s.movedToTv + s.movedToRadio;
        if (added === 0 && moved === 0) return I18N.ja.nothing;
        var parts = [];
        if (s.addedTv > 0) parts.push('テレビ +' + s.addedTv);
        if (s.addedRadio > 0) parts.push('ラジオ +' + s.addedRadio);
        if (s.movedToTv > 0) parts.push('テレビへ移動 ' + s.movedToTv);
        if (s.movedToRadio > 0) parts.push('ラジオへ移動 ' + s.movedToRadio);
        return '同期完了：' + parts.join(' · ');
      },
      err: {
        invalid_url: 'http:// または https:// で始まる有効な URL を入力してください',
        duplicate: 'この URL はすでに登録されています',
        empty_playlist: 'M3U 内容を入力するかファイルを選択してください',
        payload_too_large: '2 MB 上限を超えています。分割して取り込んでください',
        network: '本体へ接続できません。同じ Wi-Fi で QR 画面を開いたままお試しください',
        unknown: '送信に失敗しました。もう一度お試しください'
      }
    }
  };

  function detectLang() {
    var nav = (navigator.language || '').toLowerCase();
    if (nav.indexOf('ja') === 0) return 'ja';
    if (nav.indexOf('zh') === 0) {
      if (nav.indexOf('tw') >= 0 || nav.indexOf('hk') >= 0 || nav.indexOf('mo') >= 0 || nav.indexOf('hant') >= 0) {
        return 'zh-TW';
      }
      return 'zh-CN';
    }
    if (nav.indexOf('en') === 0) return 'en';
    return FALLBACK_LANG;
  }

  var lang = detectLang();
  var singleKind = 'auto';
  var m3uFallback = 'tv';
  var connected = true;
  var counts = null;
  var busy = false;

  function $(id) { return document.getElementById(id); }

  function renderText() {
    var t = I18N[lang];
    document.documentElement.lang = lang;
    $('tSub').textContent = t.sub;
    $('connDot').className = connected ? 'dot' : 'dot off';
    $('connText').textContent = connected ? t.connected : t.disconnected;
    $('countsText').textContent = counts ? t.counts(counts.tv, counts.radio) : '';
    $('tabSingle').textContent = t.tabSingle;
    $('tabM3u').textContent = t.tabM3u;
    $('lUrl').textContent = t.url;
    $('lName').textContent = t.name;
    $('streamName').placeholder = t.namePh;
    $('lKind').textContent = t.kind;
    $('kAuto').textContent = t.auto;
    $('kTv').textContent = t.tv;
    $('kRadio').textContent = t.radio;
    $('btnAdd').textContent = busy ? t.sending : t.add;
    $('lM3u').textContent = t.m3u;
    $('btnFile').textContent = t.pickFile;
    $('lFallback').textContent = t.fallback;
    $('fTv').textContent = t.tv;
    $('fRadio').textContent = t.radio;
    $('btnImport').textContent = busy ? t.sending : t.imp;
    $('tLog').textContent = t.log;
    var btns = document.querySelectorAll('#langBar .lang');
    for (var i = 0; i < btns.length; i++) {
      btns[i].classList.toggle('active', btns[i].getAttribute('data-lang') === lang);
    }
  }

  function showMsg(kind, text) {
    var el = $('feedback');
    el.className = 'msg ' + kind;
    el.textContent = text;
  }

  function addLog(text) {
    $('logCard').classList.remove('hidden');
    var li = document.createElement('li');
    li.className = 'log-item';
    li.textContent = text;
    var list = $('logList');
    list.insertBefore(li, list.firstChild);
    while (list.children.length > 8) list.removeChild(list.lastChild);
  }

  function setBusy(next) {
    busy = next;
    $('btnAdd').disabled = next;
    $('btnImport').disabled = next;
    renderText();
  }

  async function refreshStatus() {
    try {
      var res = await fetch('/api/' + TOKEN + '/status', { cache: 'no-store' });
      if (!res.ok) throw new Error('status');
      var data = await res.json();
      connected = true;
      counts = { tv: data.tv, radio: data.radio };
    } catch (_) {
      connected = false;
    }
    renderText();
  }

  async function postJson(endpoint, body) {
    setBusy(true);
    try {
      var res = await fetch('/api/' + TOKEN + '/' + endpoint, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(body)
      });
      var data = {};
      try { data = await res.json(); } catch (_) {}
      if (res.status === 404) {
        connected = false;
        renderText();
        showMsg('err', I18N[lang].err.network);
        return null;
      }
      if (!res.ok || !data.ok) {
        var code = data.error || (res.status === 413 ? 'payload_too_large' : 'unknown');
        showMsg('err', I18N[lang].err[code] || I18N[lang].err.unknown);
        return null;
      }
      connected = true;
      if (typeof data.tv === 'number' && typeof data.radio === 'number') {
        counts = { tv: data.tv, radio: data.radio };
      }
      renderText();
      return data;
    } catch (_) {
      connected = false;
      renderText();
      showMsg('err', I18N[lang].err.network);
      return null;
    } finally {
      setBusy(false);
    }
  }

  document.querySelectorAll('#langBar .lang').forEach(function (btn) {
    btn.addEventListener('click', function () {
      lang = btn.getAttribute('data-lang');
      renderText();
    });
  });

  document.querySelectorAll('.tab').forEach(function (btn) {
    btn.addEventListener('click', function () {
      var target = btn.getAttribute('data-tab');
      $('tabSingle').classList.toggle('active', target === 'single');
      $('tabM3u').classList.toggle('active', target === 'm3u');
      $('singleForm').classList.toggle('hidden', target !== 'single');
      $('m3uForm').classList.toggle('hidden', target !== 'm3u');
      $('feedback').className = 'msg';
    });
  });

  document.querySelectorAll('#singleKind .seg').forEach(function (btn) {
    btn.addEventListener('click', function () {
      singleKind = btn.getAttribute('data-kind');
      document.querySelectorAll('#singleKind .seg').forEach(function (b) {
        b.classList.toggle('active', b === btn);
      });
    });
  });

  document.querySelectorAll('#m3uFallback .seg').forEach(function (btn) {
    btn.addEventListener('click', function () {
      m3uFallback = btn.getAttribute('data-kind');
      document.querySelectorAll('#m3uFallback .seg').forEach(function (b) {
        b.classList.toggle('active', b === btn);
      });
    });
  });

  $('m3uFile').addEventListener('change', async function (ev) {
    var file = ev.target.files && ev.target.files[0];
    if (!file) return;
    $('fileName').textContent = file.name;
    if (file.size > MAX_BYTES) {
      showMsg('err', I18N[lang].err.payload_too_large);
      return;
    }
    var text = await file.text();
    $('m3uText').value = text.replace(/^\uFEFF/, '');
    $('feedback').className = 'msg';
  });

  $('singleForm').addEventListener('submit', async function (ev) {
    ev.preventDefault();
    var url = $('streamUrl').value.trim();
    var name = $('streamName').value.trim();
    var data = await postJson('channel', { url: url, name: name, kind: singleKind });
    if (!data) return;
    var kindLabel = data.channel.kind === 'radio' ? I18N[lang].radio : I18N[lang].tv;
    var text = I18N[lang].added(data.channel.name, kindLabel);
    showMsg('ok', text);
    addLog(text);
    $('streamUrl').value = '';
    $('streamName').value = '';
  });

  $('m3uForm').addEventListener('submit', async function (ev) {
    ev.preventDefault();
    var content = $('m3uText').value;
    if (!content.trim()) {
      showMsg('err', I18N[lang].err.empty_playlist);
      return;
    }
    var body = { content: content, fallback: m3uFallback };
    if (new Blob([JSON.stringify(body)]).size > MAX_BYTES) {
      showMsg('err', I18N[lang].err.payload_too_large);
      return;
    }
    var data = await postJson('m3u', body);
    if (!data) return;
    var text = I18N[lang].imported(data.summary);
    showMsg('ok', text);
    if (data.summary.addedTv + data.summary.addedRadio + data.summary.movedToTv + data.summary.movedToRadio > 0) {
      addLog(text);
      $('m3uText').value = '';
      $('fileName').textContent = '';
      $('m3uFile').value = '';
    }
  });

  renderText();
  refreshStatus();
})();
</script>
</body>
</html>
''';
