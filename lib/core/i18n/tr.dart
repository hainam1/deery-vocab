/// UI text lookup keyed by the Vietnamese source text.
///
/// Vietnamese is the source language, so it needs no catalog. A missing entry
/// falls back to the Vietnamese source, never to a key.
String tr(String source, [List<Object?> args = const []]) {
  final text = _active[source] ?? source;
  if (args.isEmpty) return text;
  return text.replaceAllMapped(_placeholder, (match) {
    final index = int.parse(match[1]!);
    return index < args.length ? '${args[index]}' : match[0]!;
  });
}

/// Translates text composed by the server, such as a notification body.
///
/// Fixed sentences are looked up directly. Sentences with a name or a number
/// are matched against [templates], which are ordinary catalog entries.
String trServer(String text, {List<String> templates = serverTemplates}) {
  if (_active.isEmpty) return text;
  if (_active.containsKey(text)) return tr(text);
  for (final template in templates) {
    final parts = template.split(_placeholder);
    final match =
        RegExp('^${parts.map(RegExp.escape).join('(.+?)')}\$').firstMatch(text);
    if (match != null) {
      return tr(template, [
        // Items and quests have translated names. People do not: a friend
        // called Phượng must not become the pet "Phoenix".
        for (var i = 1; i <= match.groupCount; i++)
          _namesCatalogEntry(template) ? tr(match[i]!) : match[i]!,
      ]);
    }
  }
  return text;
}

bool _namesCatalogEntry(String template) =>
    template.startsWith('Mua ') || template.startsWith('Nhiệm vụ: ');

final _placeholder = RegExp(r'\{(\d+)\}');
Map<String, String> _active = const {};

void useCatalog(Map<String, String> active) => _active = active;

/// Sentences written by the database. `test/core/i18n` checks that every one
/// of them still exists in the migrations.
const serverTemplates = <String>[
  'Lớp đã bị xóa: {0}',
  'Nhắc làm bài: {0}',
  'Bạn đã vào nhóm chat: {0}',
  'Bạn không còn trong nhóm chat: {0}',
  'Nhóm chat đã bị xóa: {0}',
  'Hạn {0}. Bật chia sẻ kết quả học trong lớp để bài được tính.',
  '{0} từ đang chờ bạn ôn, hạn {1}.',
  'Đã học {0}/{1} từ, hạn {2}.',
  '{0} muốn kết bạn với bạn.',
  '{0} đã chấp nhận lời mời kết bạn.',
  'Trận với {0} đã có kết quả.',
  '{0} chưa thể đấu lúc này.',
  '{0} thách bạn đấu từ vựng với {1} xu vàng.',
  '{0} thách bạn đấu từ vựng.',
  '{0} đã nhận lời. Bạn có 24 giờ để hoàn thành.',
  'Đạt mốc {0} ngày!',
  'Bạn nhận {0} xu vàng cho chuỗi bài học liên tiếp.',
  'Đã có {0} lượt chơi link của bạn. Xem ai điểm cao hơn nhé!',
  '{0} đang dỗi rồi!',
  '{0} rủ bạn cùng nuôi một quả trứng.',
  '{0} đã nhận lời. Cùng học để trứng nở nhé.',
  '{0} đang đợi bạn vào xem mặt.',
  '{0} đang đợi bạn',
  '{0} đã đập trứng',
  'Lớp {0} đứng hạng {1}!',
  '{0} vừa dán sticker lên ảnh săn từ của bạn.',
  '{0} nhắn: vào học một bài cho bé lớn nào!',
  'Thú cưng chung đạt {0} ngày',
  '{0} mới ăn một nửa',
  '{0} đã học hôm nay. Còn bạn nữa là bé lớn thêm một ngày.',
  'Hoàn thành bài học {0}',
  'Chơi lại bài học {0}',
  'Mốc {0} ngày học liên tiếp',
  'Mua {0} ×{1}',
  'Mua {0}',
  'Hoàn thành {0} bài học.',
  'Chơi lại {0} bài học.',
  'Ôn {0} từ trong bài học.',
  'Trả lời đúng {0} câu liên tiếp trong một trận.',
  'Trả lời đúng {0} câu trong đấu trường.',
  'Trả lời đúng {0} câu, mỗi câu trong 6 giây.',
  'Chơi xong {0} trận đấu.',
  'Thắng {0} trận đấu.',
  'Trả lời đúng {0} câu trong một trận.',
  'Quét {0} bức ảnh.',
  'Tìm ra {0} từ từ ảnh quét.',
  'Đạt {0} điểm trong một trận.',
  'Nhận thưởng đủ {0} nhiệm vụ trong ngày.',
  'Nhận thưởng {0} chặng bất kỳ trong chương.',
  'Học đúng ngày {0} ngày.',
  'Nhận thưởng đủ {0} nhiệm vụ trong tuần.',
  'Sở hữu {0} vật phẩm từ cửa hàng.',
  'Giữ chuỗi bài học {0} ngày.',
  'Có {0} thú cưng.',
  'Sở hữu đủ {0} món trong bộ.',
  'Nhiệm vụ: {0}',
  '+{0} xu vàng',
  '{0} ngày Deery Pro',
  '{0} xu vàng đang chờ bạn. Mã quà: {1}',
  '{0} ngày Deery Pro đang chờ bạn. Mã quà: {1}',
  'Có bạn xin vào lớp: {0}',
  '{0} đang chờ bạn duyệt.',
  'Bạn đã vào lớp: {0}',
  'Yêu cầu vào lớp chưa được duyệt: {0}',
  'Bạn không còn trong lớp: {0}',
  'Lớp đã lưu trữ: {0}',
  'Lớp hoạt động trở lại: {0}',
  'Thông báo lớp: {0}',
  'Bài tập từ mới: {0}',
  '{0}, {1} từ, hạn {2}.',
];
