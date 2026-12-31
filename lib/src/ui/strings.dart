import 'dart:ui';

import '../environment.dart';
import '../library.dart';

/// Follows the Gizlet profile's language on the device and the system locale
/// elsewhere.
final strings = Strings(
  (gizletLanguage() ?? PlatformDispatcher.instance.locale.languageCode)
      .startsWith('zh'),
);

class Strings {
  const Strings(this.zh);

  final bool zh;

  String _(String chinese, String english) => zh ? chinese : english;

  String get tv => _('电视', 'TV');
  String get radio => _('电台', 'Radio');
  String get add => _('添加', 'Add');
  String get channels => _('频道', 'Channels');
  String get play => _('播放', 'Play');
  String get stop => _('停止', 'Stop');
  String get back => _('返回', 'Back');
  String get select => _('选择', 'Select');
  String get move => _('移动', 'Move');
  String get fullscreen => _('全屏', 'Fullscreen');
  String get switchChannel => _('换台', 'Channel');
  String get info => _('信息', 'Info');
  String get live => _('直播', 'LIVE');
  String get connecting => _('连接中…', 'Connecting…');
  String get failed => _('无法播放', 'Can’t play');
  String get timeout => _('连接超时，请稍后再试', 'Connection timed out');
  String get unsupported =>
      _('当前运行时还没有媒体播放器', 'This runtime has no media player yet');
  String get pressToPlay => _('按 A 开始播放', 'Press A to play');
  String get pressForFullscreen => _('再按 A 全屏观看', 'Press A for fullscreen');
  String get pressToStop => _('再按 A 停止', 'Press A to stop');
  String get pressToRetry => _('按 A 重试', 'Press A to retry');
  String get deleteHint => _('再按一次删除', 'Press again to delete');
  String channelCount(int count) => _('$count 个频道', '$count channels');
  String nowPlaying(String name) => _('正在播放：$name', 'Now playing: $name');

  String get addTitle => _('添加频道', 'Add a channel');
  String get addSubtitle =>
      _('支持 HLS (.m3u8)、MP3、AAC 直播流', 'HLS (.m3u8), MP3 and AAC live streams');
  String get name => _('名称', 'Name');
  String get url => _('地址', 'Stream URL');
  String get type => _('类型', 'Type');
  String get save => _('保存频道', 'Save channel');
  String get namePlaceholder => _('留空则使用域名', 'Defaults to the host name');
  String get urlPlaceholder => 'https://example.com/live.m3u8';
  String get invalidUrl =>
      _('请填写 http:// 或 https:// 开头的流地址', 'Enter an http(s) stream URL');
  String get duplicate => _('这个地址已经在列表里了', 'That stream is already listed');
  String added(String name) => _('已添加「$name」', 'Added “$name”');
  String removed(String name) => _('已删除「$name」', 'Removed “$name”');

  String get importTitle => _('导入播放列表', 'Import a playlist');
  String get importHint => _(
    '把 M3U 播放列表命名为 channels.m3u 放到：',
    'Save an M3U playlist as channels.m3u in:',
  );
  String get importWebHint => _(
    '网页预览不能读取本地文件，请在设备或桌面版导入。',
    'Import works on the device and desktop builds.',
  );
  String get importTvButton => _('导入到电视', 'Import to TV');
  String get importRadioButton => _('导入到电台', 'Import to Radio');
  String get importMissing => _('没有找到 channels.m3u', 'channels.m3u not found');
  String get importNothing => _('没有发现新频道', 'No new channels found');
  String importResult(ImportSummary summary) {
    if (summary.isEmpty) return importNothing;
    if (summary.moved == 0) {
      if (summary.addedRadio == 0) {
        final n = summary.addedTv;
        return _(
          '已导入 $n 个电视频道',
          'Imported $n TV ${n == 1 ? 'channel' : 'channels'}',
        );
      }
      if (summary.addedTv == 0) {
        final n = summary.addedRadio;
        return _(
          '已导入 $n 个电台频道',
          'Imported $n radio ${n == 1 ? 'channel' : 'channels'}',
        );
      }
      return _(
        '已导入 ${summary.addedTv} 个电视、${summary.addedRadio} 个电台频道',
        'Imported ${summary.addedTv} TV, ${summary.addedRadio} radio',
      );
    }
    if (summary.added == 0) {
      if (summary.movedToTv == 0) {
        return _(
          '已将 ${summary.movedToRadio} 个频道移至电台',
          'Moved ${summary.movedToRadio} to Radio',
        );
      }
      if (summary.movedToRadio == 0) {
        return _(
          '已将 ${summary.movedToTv} 个频道移至电视',
          'Moved ${summary.movedToTv} to TV',
        );
      }
      return _(
        '已更新 ${summary.moved} 个频道分类',
        'Updated ${summary.moved} channels',
      );
    }
    return _(
      '已导入 ${summary.added} 个，移动 ${summary.moved} 个频道',
      'Imported ${summary.added}, moved ${summary.moved}',
    );
  }

  String get qrTitle => _('手机扫码添加', 'Add from phone');
  String get qrHint => _(
    '手机连同一 Wi-Fi 扫码，粘贴流地址或导入 M3U 列表。',
    'Scan on the same Wi-Fi to paste URLs or import M3U.',
  );
  String get qrWebHint => _(
    '网页预览不支持局域网扫码导入，请在设备或桌面版使用。',
    'QR import works on the device and desktop builds.',
  );
  String get qrOpenButton => _('显示二维码', 'Show QR code');
  String get qrStarting => _('正在启动局域网服务…', 'Starting local server…');
  String get qrListening => _('服务运行中', 'Listening');
  String get qrInstruction => _(
    '手机与掌机连同一 Wi-Fi，扫码或在浏览器打开下方地址：',
    'Connect your phone to the same Wi-Fi and scan or open:',
  );
  String get qrWaiting => _(
    '等待手机提交… 提交后会自动保存并刷新频道列表',
    'Waiting for submissions… Channels appear immediately.',
  );
  String qrSyncedCount(int count) => _(
    '本次已同步 $count 个频道',
    'Synced $count ${count == 1 ? 'channel' : 'channels'}',
  );
  String get qrRefresh => _('刷新链接', 'Refresh');
  String get qrRetry => _('重试', 'Retry');
  String get qrNoNetworkTitle => _('未检测到局域网连接', 'No Wi-Fi or LAN network');
  String get qrNoNetworkBody => _(
    '请先在系统设置中连接 Wi-Fi，再按 A 重试。',
    'Connect the handheld to Wi-Fi in Settings, then press A to retry.',
  );
  String get qrErrorTitle => _('无法启动局域网服务', 'Could not start local server');

  String get aboutTitle => _('关于预设频道', 'About the presets');
  String get aboutBody => _(
    '预设频道来自广播机构官方公开的直播流。你添加的频道只保存在本机。',
    'Presets are public streams published by their broadcasters. '
        'Channels you add stay on this device.',
  );

  String get keyboardHint => _(
    'A 输入 · B 完成 · 支持键盘输入和粘贴',
    'A types · B done · Keyboard and paste work',
  );
  String get done => _('完成', 'Done');
  String get space => _('空格', 'Space');
  String get custom => _('自定义', 'Custom');
  String get madeWith => 'Gizlet · Flutter';
}
