import 'dart:ui';

import '../environment.dart';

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
  String get importButton => _('导入 channels.m3u', 'Import channels.m3u');
  String get importMissing => _('没有找到 channels.m3u', 'channels.m3u not found');
  String get importNothing => _('没有发现新频道', 'No new channels found');
  String imported(int count) =>
      _('导入了 $count 个新频道', 'Imported $count new channels');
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
