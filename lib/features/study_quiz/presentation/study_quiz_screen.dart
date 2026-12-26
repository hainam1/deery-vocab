import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/i18n/tr.dart';
import '../../../shared/share/share_links.dart';
import '../../../shared/share/share_picture.dart';
import '../../../shared/widgets/app_back_button.dart';
import '../../../shared/widgets/graph_paper_background.dart';
import '../../../shared/widgets/ink_card.dart';
import '../../../shared/widgets/sticker_button.dart';
import '../../pet_shop/presentation/widgets/pet_stage.dart';
import '../domain/study_quiz.dart';
import 'study_quiz_card.dart';

/// Open to everyone, also without an account.
class StudyQuizScreen extends StatefulWidget {
  const StudyQuizScreen({super.key, required this.isSignedIn, this.friend});

  final bool isSignedIn;

  /// The result of the person who sent the link.
  final StudyZodiac? friend;

  @override
  State<StudyQuizScreen> createState() => _StudyQuizScreenState();
}

class _StudyQuizScreenState extends State<StudyQuizScreen> {
  static const _answerColors = [
    AppColors.yellow,
    AppColors.mint,
    AppColors.pink,
    Color(0xFFB9E4FF),
  ];

  final _picture = GlobalKey();
  final _choices = <int>[];
  bool _started = false;

  void _back() {
    if (_choices.isNotEmpty && _choices.length < studyQuestions.length) {
      setState(_choices.removeLast);
    } else if (context.canPop()) {
      context.pop();
    } else {
      context.go(widget.isSignedIn ? '/home' : '/auth');
    }
  }

  void _restart() => setState(_choices.clear);

  @override
  Widget build(BuildContext context) {
    final Widget page;
    if (!_started) {
      page = _intro();
    } else if (_choices.length < studyQuestions.length) {
      page = _question();
    } else {
      page = _result(studyZodiacFor(_choices));
    }
    return GraphPaperScaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 10, 16, 4),
              child: Row(
                children: [
                  AppBackButton(
                      key: const Key('study-quiz-back'), onPressed: _back),
                  Expanded(
                    child: Text(
                      tr('Bạn là con giáp học kiểu gì?'),
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 220),
                child: KeyedSubtree(
                  key: ValueKey(_started ? _choices.length : -1),
                  child: page,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _scroll(List<Widget> children, {double maxWidth = 560}) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      );

  Widget _intro() {
    final friend = widget.friend;
    return _scroll([
      if (friend != null) ...[
        InkCard(
          key: const Key('study-quiz-friend'),
          color: AppColors.mint,
          child: Row(
            children: [
              SizedBox.square(
                dimension: 84,
                child: PetStage(
                  loadout: {'pet': friend.petId},
                  showBackground: false,
                  semanticLabel: tr(friend.name),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  tr('Bạn của cậu là {0}: “{1}” Còn cậu thì sao?',
                      [tr(friend.name), tr(friend.roast)]),
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
      ],
      InkCard(
        radius: 24,
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            LayoutBuilder(
              builder: (context, box) {
                final columns = box.maxWidth >= 460 ? 6 : 4;
                final size = box.maxWidth / columns;
                return Wrap(
                  children: [
                    for (final animal in studyZodiacs)
                      SizedBox(
                        width: size,
                        height: size * 1.1,
                        child: PetStage(
                          loadout: {'pet': animal.petId},
                          showBackground: false,
                          animate: false,
                          semanticLabel: tr(animal.name),
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 14),
            Text(
              tr('6 câu hỏi, 1 phút, bóc phốt nhẹ'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 22,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              tr('Trả lời thật lòng nhé. Không cần đăng ký.'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.mutedInk,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      StickerButton(
        key: const Key('study-quiz-start'),
        label: tr('Xem tớ là con gì'),
        surfaceColor: AppColors.duoGreen,
        minHeight: 56,
        fontSize: 18,
        expand: true,
        onPressed: () => setState(() => _started = true),
      ),
    ]);
  }

  Widget _question() {
    final index = _choices.length;
    final question = studyQuestions[index];
    return _scroll([
      Semantics(
        label: tr('Câu {0}/{1}', [index + 1, studyQuestions.length]),
        excludeSemantics: true,
        child: Row(
          children: [
            for (var i = 0; i < studyQuestions.length; i++)
              Expanded(
                child: Container(
                  height: 12,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    color:
                        i <= index ? AppColors.duoGreen : AppColors.softWhite,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppColors.ink, width: 1.8),
                  ),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      Center(
        child: SizedBox(
          width: 150,
          height: 150,
          // A different animal looks on each time, without hinting a result.
          child: PetStage(
            loadout: {
              'pet': studyZodiacs[index * 5 % studyZodiacs.length].petId,
            },
            showBackground: false,
          ),
        ),
      ),
      InkCard(
        radius: 22,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
        child: Text(
          tr(question.title),
          key: const Key('study-quiz-question'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: 22,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
      const SizedBox(height: 18),
      for (final (choice, answer) in question.answers.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: StickerButton(
            key: Key('study-quiz-answer-$choice'),
            label: tr(answer.label),
            surfaceColor: _answerColors[choice],
            minHeight: 58,
            fontSize: 16,
            expand: true,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            onPressed: () => setState(() => _choices.add(choice)),
          ),
        ),
    ]);
  }

  Widget _result(StudyZodiac animal) => LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth >= 860;
          final picture = Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                // The whole picture stays visible above its buttons.
                maxHeight: math.max(420, box.maxHeight - (wide ? 110 : 150)),
              ),
              child: InkCard(
                radius: 22,
                padding: EdgeInsets.zero,
                clip: true,
                elevation: 5,
                child: SharePicture(
                  boundary: _picture,
                  child: StudyQuizCard(
                    key: const Key('study-quiz-card'),
                    animal: animal,
                  ),
                ),
              ),
            ),
          );
          final share = ShareButtons(
            boundary: _picture,
            fileName: 'deery-${animal.petId}.png',
            text: tr('Tớ là {0}: “{1}” Còn cậu là con giáp học kiểu gì?',
                [tr(animal.name), tr(animal.roast)]),
            link: publicLink('/quiz?from=${animal.petId}'),
          );
          final details = _details(animal);
          if (!wide) {
            return _scroll(
              [picture, const SizedBox(height: 14), share, details],
              maxWidth: 460,
            );
          }
          return _scroll([
            Row(
              children: [
                Expanded(child: picture),
                const SizedBox(width: 28),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [share, details],
                  ),
                ),
              ],
            ),
          ], maxWidth: 960);
        },
      );

  Widget _details(StudyZodiac animal) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 16),
          InkCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _line(Icons.star_rounded, tr('Điểm mạnh'), tr(animal.strength)),
                const SizedBox(height: 12),
                _line(
                    Icons.lightbulb_rounded, tr('Mẹo cho cậu'), tr(animal.tip)),
                const Divider(height: 26, color: AppColors.ink),
                Row(
                  children: [
                    Expanded(child: _pal(tr('Hợp cạ'), animal.mateId)),
                    Expanded(child: _pal(tr('Khắc tinh'), animal.rivalId)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          StickerButton(
            key: const Key('study-quiz-next'),
            label: widget.isSignedIn
                ? tr('Gặp {0} ở cửa hàng', [tr(animal.name)])
                : tr('Tạo tài khoản, nuôi thú cưng miễn phí'),
            surfaceColor: AppColors.yellow,
            minHeight: 52,
            fontSize: 15,
            expand: true,
            onPressed: () => context.go(
                widget.isSignedIn ? '/pet-shop?tab=pet' : '/auth?mode=signup'),
          ),
          const SizedBox(height: 12),
          StickerButton(
            key: const Key('study-quiz-again'),
            label: tr('Làm lại'),
            minHeight: 48,
            fontSize: 15,
            expand: true,
            onPressed: _restart,
          ),
        ],
      );

  Widget _line(IconData icon, String title, String body) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.orangeText, size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$title\n',
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                  TextSpan(text: body),
                ],
              ),
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      );

  Widget _pal(String label, String petId) {
    final pal = studyZodiacById(petId)!;
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.mutedInk,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
        SizedBox.square(
          dimension: 84,
          child: PetStage(
            loadout: {'pet': pal.petId},
            showBackground: false,
            animate: false,
            semanticLabel: tr(pal.name),
          ),
        ),
        Text(
          tr(pal.name),
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: 15,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}
