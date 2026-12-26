/// "Which zodiac animal do you study like?" — six questions, twelve results.
///
/// Everything runs on the device, so a visitor without an account can play.
class StudyZodiac {
  const StudyZodiac({
    required this.petId,
    required this.name,
    required this.kind,
    required this.roast,
    required this.strength,
    required this.tip,
    required this.mateId,
    required this.rivalId,
    required this.scene,
    required this.diligence,
    required this.stamina,
    required this.sleepiness,
  });

  /// The same id as the pet in the shop, also used in the shared link.
  final String petId;
  final String name;
  final String kind;
  final String roast;
  final String strength;
  final String tip;
  final String mateId;
  final String rivalId;
  final String scene;

  /// Playful scores out of 100 for the picture.
  final int diligence;
  final int stamina;
  final int sleepiness;
}

class StudyAnswer {
  const StudyAnswer(this.label, this.animals);

  final String label;

  /// Three animals this answer fits, best first: 3, 2 and 1 points.
  final List<String> animals;
}

class StudyQuestion {
  const StudyQuestion(this.title, this.answers);

  final String title;
  final List<StudyAnswer> answers;
}

StudyZodiac? studyZodiacById(String? petId) {
  for (final animal in studyZodiacs) {
    if (animal.petId == petId) return animal;
  }
  return null;
}

/// The result for one chosen answer index per question. A draw goes to the
/// animal that was the best fit earliest, so the same answers always agree.
StudyZodiac studyZodiacFor(List<int> choices) {
  assert(choices.length == studyQuestions.length);
  final scores = <String, int>{};
  final bestFits = <String>[];
  for (final (index, choice) in choices.indexed) {
    final animals = studyQuestions[index].answers[choice].animals;
    bestFits.add(animals.first);
    for (final (place, animal) in animals.indexed) {
      scores[animal] = (scores[animal] ?? 0) + 3 - place;
    }
  }
  var winner = bestFits.first;
  for (final animal in bestFits) {
    if (scores[animal]! > scores[winner]!) winner = animal;
  }
  return studyZodiacById(winner)!;
}

// Each question offers every animal once, so no animal is favoured.
const studyQuestions = [
  StudyQuestion('Chuông nhắc học bài vừa reo. Cậu…', [
    StudyAnswer('Bật dậy học liền, chuỗi ngày là mạng sống!',
        ['pet_rooster', 'pet_ox', 'pet_tiger']),
    StudyAnswer('Ngủ thêm năm phút. Tỉnh dậy đã sáng hôm sau.',
        ['pet_goat', 'pet_pig', 'pet_snake']),
    StudyAnswer('Mở điện thoại để học, một tiếng sau vẫn lướt video.',
        ['pet_monkey', 'pet_cat', 'pet_rat']),
    StudyAnswer('Rủ bạn học chung, rồi cả hai ngồi tám chuyện.',
        ['pet_dog', 'pet_horse', 'pet_dragon']),
  ]),
  StudyQuestion('Gặp một từ khó nhằn, cậu…', [
    StudyAnswer('Chép ra giấy tới khi thuộc thì thôi.',
        ['pet_ox', 'pet_snake', 'pet_rooster']),
    StudyAnswer('Bịa một câu vần thật buồn cười để nhớ.',
        ['pet_rat', 'pet_monkey', 'pet_dog']),
    StudyAnswer('Tức quá! Phải hạ gục nó bằng được.',
        ['pet_tiger', 'pet_dragon', 'pet_horse']),
    StudyAnswer(
        'Bỏ qua. Có duyên sẽ gặp lại.', ['pet_cat', 'pet_goat', 'pet_pig']),
  ]),
  StudyQuestion('Mai kiểm tra rồi. Tối nay cậu…', [
    StudyAnswer('Nhồi một đêm bằng cả tháng cộng lại.',
        ['pet_horse', 'pet_tiger', 'pet_monkey']),
    StudyAnswer('Lập kế hoạch ôn thật đẹp, tô đủ năm màu.',
        ['pet_dragon', 'pet_rooster', 'pet_ox']),
    StudyAnswer('Bảo cả lớp “tớ chưa học gì” nhưng thuộc hết rồi.',
        ['pet_snake', 'pet_rat', 'pet_cat']),
    StudyAnswer(
        'Ăn một bữa thật ngon lấy sức đã.', ['pet_pig', 'pet_dog', 'pet_goat']),
  ]),
  StudyQuestion('Vừa thua bạn thân trong đấu trường, cậu…', [
    StudyAnswer('Đấu lại! Đấu tới khi thắng mới thôi.',
        ['pet_tiger', 'pet_horse', 'pet_rooster']),
    StudyAnswer(
        'Khen bạn giỏi rồi rủ đi trà sữa.', ['pet_dog', 'pet_pig', 'pet_goat']),
    StudyAnswer('Im lặng. Tuần sau bạn ấy sẽ biết tay.',
        ['pet_snake', 'pet_ox', 'pet_rat']),
    StudyAnswer('Đổ tại mạng lag.', ['pet_monkey', 'pet_cat', 'pet_dragon']),
  ]),
  StudyQuestion('Trong nhóm chat lớp, cậu là người…', [
    StudyAnswer('Khoe chuỗi ngày học lúc 5 giờ sáng.',
        ['pet_rooster', 'pet_dog', 'pet_ox']),
    StudyAnswer('Đọc hết tin nhắn nhưng chẳng bao giờ trả lời.',
        ['pet_goat', 'pet_snake', 'pet_cat']),
    StudyAnswer(
        'Gửi mẹo lạ kèm ảnh chế.', ['pet_rat', 'pet_monkey', 'pet_pig']),
    StudyAnswer('Lập hẳn nhóm mới tên “Quyết tâm 9.0”.',
        ['pet_dragon', 'pet_tiger', 'pet_horse']),
  ]),
  StudyQuestion('Học xong một bài, cậu tự thưởng…', [
    StudyAnswer('Thêm một bài nữa.', ['pet_ox', 'pet_rooster', 'pet_tiger']),
    StudyAnswer(
        'Một ly trà sữa, thêm trân châu.', ['pet_pig', 'pet_goat', 'pet_dog']),
    StudyAnswer('Bộ đồ mới cho thú cưng.', ['pet_cat', 'pet_rat', 'pet_snake']),
    StudyAnswer(
        'Nghỉ xả hơi… một tháng.', ['pet_horse', 'pet_dragon', 'pet_monkey']),
  ]),
];

const studyZodiacs = [
  StudyZodiac(
    petId: 'pet_rat',
    name: 'Tí Lém',
    kind: 'Học ít, mẹo nhiều',
    roast: 'Dành 2 tiếng tìm mẹo để khỏi phải học 20 phút.',
    strength: 'Nhớ dai nhờ những câu vần không ai hiểu nổi.',
    tip: 'Chụp đồ vật quanh bàn học, gắn mẹo của cậu vào từng từ.',
    mateId: 'pet_dragon',
    rivalId: 'pet_horse',
    scene: 'bg_library',
    diligence: 45,
    stamina: 60,
    sleepiness: 30,
  ),
  StudyZodiac(
    petId: 'pet_ox',
    name: 'Sửu Chăm',
    kind: 'Máy cày từ vựng',
    roast: 'Người ta nghỉ lễ, cậu nghỉ giữa hai bài học.',
    strength: 'Chậm mà chắc, từ nào vào đầu là ở lại luôn.',
    tip: 'Thỉnh thoảng đấu một trận cho vui, đừng cày mãi một mình.',
    mateId: 'pet_rat',
    rivalId: 'pet_goat',
    scene: 'bg_rice',
    diligence: 98,
    stamina: 95,
    sleepiness: 15,
  ),
  StudyZodiac(
    petId: 'pet_tiger',
    name: 'Dần Oai',
    kind: 'Học vì cay cú',
    roast: 'Không ai thách thì không học. Thua một câu, thức cả đêm.',
    strength: 'Càng áp lực càng bùng nổ, không ngán đối thủ nào.',
    tip: 'Gửi link thách đấu cho người cậu muốn thắng nhất.',
    mateId: 'pet_horse',
    rivalId: 'pet_monkey',
    scene: 'bg_concert',
    diligence: 70,
    stamina: 80,
    sleepiness: 20,
  ),
  StudyZodiac(
    petId: 'pet_cat',
    name: 'Mão Mướt',
    kind: 'Vào app để ngắm thú cưng',
    roast: 'Tủ đồ thú cưng 50 món, vốn từ 5 từ.',
    strength: 'Mắt thẩm mỹ mười điểm, album lúc nào cũng xinh.',
    tip: 'Mỗi món đồ mới, học luôn tên của nó.',
    mateId: 'pet_pig',
    rivalId: 'pet_rooster',
    scene: 'bg_cafe',
    diligence: 25,
    stamina: 40,
    sleepiness: 75,
  ),
  StudyZodiac(
    petId: 'pet_dragon',
    name: 'Thìn Vàng',
    kind: 'Chúa tể kế hoạch',
    roast: 'Kế hoạch 10 trang, học được đúng trang bìa.',
    strength: 'Mục tiêu to, rủ được cả hội cùng học.',
    tip: 'Hôm nay chỉ cần 5 từ. Kế hoạch để mai viết tiếp.',
    mateId: 'pet_rooster',
    rivalId: 'pet_dog',
    scene: 'bg_castle',
    diligence: 50,
    stamina: 35,
    sleepiness: 40,
  ),
  StudyZodiac(
    petId: 'pet_snake',
    name: 'Tỵ Xinh',
    kind: 'Âm thầm học, âm thầm top 1',
    roast: 'Câu nói dối hay dùng nhất: “Tớ chưa học gì đâu”.',
    strength: 'Tập trung đáng sợ, không cần ai nhắc.',
    tip: 'Khoe một lần đi, bạn bè cũng cần động lực mà.',
    mateId: 'pet_ox',
    rivalId: 'pet_pig',
    scene: 'bg_moon',
    diligence: 90,
    stamina: 85,
    sleepiness: 25,
  ),
  StudyZodiac(
    petId: 'pet_horse',
    name: 'Ngọ Phi',
    kind: 'Phi nước đại rồi mất hút',
    roast: 'Học 3 ngày, nghỉ 30 ngày.',
    strength: 'Lúc có hứng thì không ai đuổi kịp.',
    tip: 'Nuôi chung thú cưng với một người bạn để khỏi bỏ cuộc.',
    mateId: 'pet_tiger',
    rivalId: 'pet_ox',
    scene: 'bg_meadow',
    diligence: 60,
    stamina: 10,
    sleepiness: 45,
  ),
  StudyZodiac(
    petId: 'pet_goat',
    name: 'Mùi Mềm',
    kind: 'Mở sách ra là buồn ngủ',
    roast: 'Đếm từ vựng thay đếm cừu. Tới từ thứ 3 đã ngủ.',
    strength: 'Bình tĩnh tuyệt đối, đi thi không run bao giờ.',
    tip: 'Học lúc vừa thức dậy, đừng học trên giường.',
    mateId: 'pet_cat',
    rivalId: 'pet_tiger',
    scene: 'bg_lavender',
    diligence: 30,
    stamina: 45,
    sleepiness: 99,
  ),
  StudyZodiac(
    petId: 'pet_monkey',
    name: 'Thân Nghịch',
    kind: 'Đa nhiệm nhưng không nhiệm nào xong',
    roast: 'Mở 20 thẻ trình duyệt, thẻ học nằm cuối cùng.',
    strength: 'Bắt chước phát âm siêu nhanh, học qua video cực đỉnh.',
    tip: 'Chơi đấu trường 60 giây: vừa đủ trước khi cậu chán.',
    mateId: 'pet_snake',
    rivalId: 'pet_dragon',
    scene: 'bg_arcade',
    diligence: 35,
    stamina: 25,
    sleepiness: 10,
  ),
  StudyZodiac(
    petId: 'pet_rooster',
    name: 'Dậu Sớm',
    kind: 'Chuỗi ngày học là danh dự',
    roast: '5 giờ sáng học, 5 giờ 1 phút khoe.',
    strength: 'Đều như đồng hồ, chưa từng để tắt lửa.',
    tip: 'Kéo thêm một người bạn dậy sớm cùng cậu.',
    mateId: 'pet_snake',
    rivalId: 'pet_cat',
    scene: 'bg_school',
    diligence: 92,
    stamina: 90,
    sleepiness: 5,
  ),
  StudyZodiac(
    petId: 'pet_dog',
    name: 'Tuất Trung',
    kind: 'Bạn đâu tớ đó',
    roast: 'Bạn học thì học. Bạn nghỉ thì nghỉ trước cả bạn.',
    strength: 'Học nhóm vui nhất hội, chẳng bỏ ai lại phía sau.',
    tip: 'Rủ cả lớp vào đại chiến, cậu sẽ học hăng gấp đôi.',
    mateId: 'pet_horse',
    rivalId: 'pet_snake',
    scene: 'bg_picnic',
    diligence: 55,
    stamina: 65,
    sleepiness: 35,
  ),
  StudyZodiac(
    petId: 'pet_pig',
    name: 'Hợi Tròn',
    kind: 'Học 5 phút, ăn mừng 5 tiếng',
    roast: 'Thuộc 5 từ, tự thưởng 2 ly trà sữa.',
    strength: 'Vui vẻ bền bỉ, học kiểu gì cũng thấy đáng yêu.',
    tip: 'Săn ảnh đồ ăn: món nào chụp được là từ đó thuộc luôn.',
    mateId: 'pet_goat',
    rivalId: 'pet_rooster',
    scene: 'bg_boba',
    diligence: 40,
    stamina: 55,
    sleepiness: 80,
  ),
];
