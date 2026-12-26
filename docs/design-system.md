# NeoBrutal EdTech — App Design System

> Nguồn chuẩn cho ngôn ngữ hình ảnh của Deery Vocab. Token thực thi nằm trong
> `lib/core/constants/app_colors.dart` và theme/widget của ứng dụng; khi tài
> liệu và code lệch nhau, cần đồng bộ có chủ đích thay vì tạo thêm bảng token.

Style blend: Neo‑Brutalism 55% · Swiss / International Style 25% · Memphis 10% · Modern EdTech / Creator Economy 10%

1. Design Direction

Phong cách của app phải tạo cảm giác:

Bold · Friendly · Modern · Educational · Structured · Editorial · Approachable · Creator-led

Công thức tổng thể:

Neo‑Brutal visual + Swiss structure + Memphis personality + EdTech usability

Vai trò của từng lớp phong cách:

Neo‑Brutalism 55% → cá tính thương hiệu: viền đen, shadow cứng, màu phẳng, card rõ khối.

Swiss 25% → giữ UI gọn và chuyên nghiệp: grid, căn hàng, typography, hierarchy, whitespace.

Memphis 10% → thêm năng lượng và khả năng nhận diện bằng hình học vui nhộn.

Modern EdTech 10% → tạo cảm giác học tập hiện đại qua progress, streak, badge, template, personalization và feedback.

Shape Direction

Ngôn ngữ hình học xuyên suốt app:

Square / Rectangle  → mặc định
Slight Radius       → làm mềm vừa đủ
Pill                → chỉ dành cho tag/chip/status
Hard Shadow         → tạo độ nổi và chiều sâu

Ưu tiên cảm giác boxy và chắc khối hơn cảm giác mềm, tròn, “cute”.

Nguyên tắc cân bằng

Giữ tổng thể khoảng:

65% clean / structured

35% playful / brutalist

Neo‑Brutalism phải tạo cá tính, không được làm UI trở nên thô, nặng hoặc hỗn loạn.

2. Design DNA

Các yếu tố cốt lõi phải xuất hiện xuyên suốt hệ thống:

Typography sans-serif đậm, phân cấp rõ.

Viền đen rõ trên component chính.

Hard offset shadow, không blur.

Màu pastel bão hòa, dạng flat.

Cream / off-white là nền trung tính chính.

Card và button ưu tiên hình vuông / chữ nhật, chỉ bo góc nhẹ.

Box shadow cứng, lệch rõ và đủ dày để tạo cảm giác khối nổi.

Grid và alignment theo tinh thần Swiss.

Semantic highlight: màu dùng để nhấn thông tin có ý nghĩa.

Nếu nhiều yếu tố trên bị loại bỏ cùng lúc, giao diện sẽ mất chất NeoBrutal EdTech.

3. Visual Hierarchy

Mỗi màn hình có 4 tầng ưu tiên:

Primary focal point — tiêu đề / nhiệm vụ chính.

Interactive content — card, CTA, lựa chọn chính.

Supporting information — mô tả, caption, helper text.

Metadata / decoration — badge nhỏ, Memphis shape, thông tin phụ.

Quy tắc

Một màn hình chỉ nên có 1 mục tiêu chính.

Một màn hình chỉ nên có 1 CTA nổi trội nhất.

Không để tất cả component cùng “gào”.

Decoration không được cạnh tranh với nội dung học tập.

4. Color System

4.1 Core Palette

INK_BLACK      #1A1A1A
CREAM          #FAF6EA
WHITE_SOFT     #FFFDF7

YELLOW         #FFD36B
CORAL          #F8785B
MINT           #88C4A0
BLUE           #5CA6E7
PINK           #EAB0C1
LAVENDER       #B5A0E1
DARK_GREEN     #31483D

Có thể tinh chỉnh nhẹ cho khả năng hiển thị trên Android/iOS, nhưng quan hệ tương phản phải giữ nguyên.

4.2 Color Roles

Gợi ý semantic role:

Background          CREAM / WHITE_SOFT
Primary Ink         INK_BLACK

Primary CTA         YELLOW
Success             MINT / DARK_GREEN
Info                BLUE
Creative / Custom   LAVENDER
Warning / Attention CORAL
Soft Accent         PINK

4.3 Color Composition

Mỗi màn hình nên gần với:

60% Base
30% Secondary
10% Accent

Không chia đều tất cả màu pastel.

Mỗi màn hình cần có một màu dominant.

4.4 Contrast

Dùng chữ đen trên:

cream

yellow

mint

coral

blue

pink

lavender

Dùng chữ trắng/cream chủ yếu trên:

black

dark green

Không dùng chữ trắng trên nền xanh lá, cam, xanh dương, coral, mint hay vàng.

Chữ thường cần độ tương phản từ 4,5 trở lên, chữ lớn và biểu tượng từ 3 trở lên. `StickerButton` tự chọn màu chữ đọc được theo nền (`AppColors.readableOn`). Khi cần chữ hoặc biểu tượng có màu trên nền sáng, dùng `redText`, `orangeText`, `greenText`, `blueText`, không dùng màu nền rực.

App chỉ có một giao diện sáng, kể cả khi máy để chế độ tối.

Không dùng

gradient làm visual chính

glassmorphism

neon glow

metallic

glossy effect

background xám corporate quá nhiều

5. Typography

5.1 Font

Ưu tiên:

Inter

Fallback / alternative:

Be Vietnam Pro
Manrope
Archivo
Plus Jakarta Sans
Geist Sans
Arial / sans-serif

Quy tắc

Toàn app ưu tiên 1 font family.

Tối đa 1 font accent nếu thật sự cần cho branding.

Typography là hero; icon và decoration chỉ hỗ trợ.

5.2 Mobile Type Scale

Display / Hero   30–36sp | 800–900
H1               26–30sp | 800
H2               22–26sp | 750–800
H3               18–22sp | 700–800
Body             14–16sp | 400–500
Small            12–13sp | 500–700
Eyebrow / Label  11–13sp | 700–800
Button           14–16sp | 700–800

Heading

Ngắn.

Trực tiếp.

Tối đa khoảng 2–3 dòng.

Ưu tiên căn trái.

Letter spacing có thể hơi âm với heading lớn.

Eyebrow / Small Label

Có thể uppercase:

HỌC HÔM NAY
MẪU NOTE
BƯỚC 01
THÀNH TỰU

Không dùng uppercase cho toàn bộ giao diện.

6. Semantic Text Highlight

Có thể dùng block màu hình chữ nhật để nhấn từ khóa.

Ví dụ:

Quét ảnh → học TỪ VỰNG

Trong đó TỪ VỰNG có background màu accent.

Quy tắc

Chỉ highlight thông tin có ý nghĩa.

Khoảng 15–25% headline là đủ.

Highlight thường vuông hoặc bo rất nhẹ.

Không highlight toàn bộ câu nếu không cần.

Không dùng highlight chỉ để “cho đẹp”.

7. Border System

Viền đen là signature element nhưng không áp dụng vô tội vạ.

Mobile Tokens

Primary Card      2.5–3px
Primary Button    2.5–3px
Secondary Card    2px
Input             2px
Pill / Badge      2px
Divider           1–1.5px

Default:

#1A1A1A

Nên có border

CTA

action card

selected template

modal quan trọng

challenge / achievement card

creator/custom component

Có thể giảm border

list row thông thường

metadata

secondary information

background container

Không biến “viền đen mọi thứ” thành quy tắc bắt buộc.

8. Shadow System

Shadow là một trong những signature mạnh nhất của hệ thống.

Mục tiêu là làm các box có cảm giác nổi thành khối, giống một mảnh giấy/card dày đặt trên nền.

Chỉ dùng hard offset shadow:

Không blur.

Không glow.

Không shadow mờ.

Shadow phải nhìn thấy rõ ngay cả trên màn hình nhỏ.

Hướng mặc định: bottom-right.

Mobile Tokens

Hero / Primary Box
x: +8–10px
y: +8–10px
blur: 0
spread: 0

Standard Card / Button
x: +6–8px
y: +6–8px
blur: 0

Secondary Box
x: +4–6px
y: +4–6px
blur: 0

Small Element
x: +2–4px
y: +2–4px
blur: 0

Shadow color mặc định:

#1A1A1A

Box Shadow Priority

Shadow mạnh nhất dành cho:

Primary CTA.

Action card.

Selected card.

Modal / bottom sheet quan trọng.

Achievement / challenge card.

Các row thông thường hoặc metadata có thể không cần shadow.

Pressed State

Khi nhấn:

component translate: +3–4px X/Y
shadow offset giảm tương ứng

Ví dụ:

Default:
box-shadow: 8px 8px 0 #1A1A1A

Pressed:
transform: translate(4px, 4px)
box-shadow: 4px 4px 0 #1A1A1A

Hiệu ứng này phải tạo cảm giác box được ấn xuống thật, không phải animation mềm.

9. Radius System

Ngôn ngữ hình khối chính:

Square-first / rectangular-first.

Card, button và box ưu tiên hình vuông hoặc chữ nhật, chỉ bo góc nhẹ để giữ cảm giác thân thiện mà không mất chất Neo‑Brutal.

Mobile Radius Tokens

Hero / Large Card   10–12px
Standard Card       8–10px
Small Card          6–8px
Button              8–10px
Input               8–10px
Modal / BottomSheet 10–14px
Text Highlight      0–3px
Pill / Tag          999px

Quy tắc hình khối

80–90% component chính dùng square / rectangular geometry.

Chỉ pill, tag, chip, status badge mới được bo tròn hoàn toàn.

Không dùng card bo 20–28px như phong cách soft SaaS.

Không biến button thành capsule nếu không có lý do chức năng.

Radius giữa các component phải có hệ thống, không thay đổi ngẫu nhiên.

Visual Target

Đúng:

┌──────────────┐
│              │
│    CARD      │
│              │
└──────────────┘
      ████████  ← hard shadow lệch

Tránh:

╭──────────────╮
│  soft card   │
╰──────────────╯

Mục tiêu là boxy, chunky, rõ cạnh, nhưng vẫn đủ thân thiện cho EdTech.

10. Spacing System

Dùng hệ thống theo bội của 4, ưu tiên nhịp 8pt:

4
8
12
16
20
24
32
40
48
64

Recommended Mobile Spacing

Screen horizontal padding   20–24
Section gap                 24–32
Large card padding          20–24
Standard card padding       16–20
Small card padding          12–16
Icon → Text                 8–12
Title → Supporting text     6–10
CTA vertical padding        14–18

Không sử dụng spacing ngẫu nhiên nếu không có lý do.

11. Swiss Grid & Alignment

Swiss Style là hệ thống kiểm soát độ “ồn” của Neo‑Brutalism.

Quy tắc

Dùng grid nhất quán.

Edge của card nên thẳng hàng.

Ưu tiên left alignment.

Giữ baseline rõ ràng.

Không center toàn màn hình chỉ vì trông “cân”.

Center alignment phù hợp cho:

icon trong button/card

số trong badge

compact empty state

badge / chip ngắn

một CTA riêng biệt

Không phù hợp

đoạn body dài

danh sách option

settings

form

màn hình học có nhiều thông tin

12. Negative Space

Whitespace là một phần của design.

Mục tiêu:

khoảng 20–35% màn hình có không gian thở khi nội dung cho phép.

không cố lấp kín màn hình.

tránh xếp CTA, card, decoration sát nhau.

Một màn hình tốt thường có:

1 Hero / Header Area
+
1 Main Content System
+
1 Primary Action

13. Core Component Library

Hạn chế tự tạo component mới nếu component hiện có đã giải quyết được vấn đề.

13.1 Primary Button

Accent background
Black border
**Strong hard shadow**
**Square / rectangular shape with slight radius**
Bold label
Optional icon

Ví dụ:

[ 📷  QUÉT ẢNH ]

State

Default → hard shadow đầy đủ.

Pressed → translate xuống/phải.

Disabled → giảm saturation + shadow nhẹ/không shadow.

Loading → giữ width ổn định, dùng spinner đơn giản.

Success → check icon + semantic green/mint.

13.2 Secondary Button

Cream / white background
Black border
Shadow nhỏ hơn Primary nhưng vẫn rõ
Square / rectangular shape
Black text

Không cạnh tranh thị giác với Primary CTA.

13.3 Action Card

Dùng cho:

Chụp ảnh.

Tải ảnh.

Ôn từ.

Tạo bộ từ.

Challenge.

Cấu trúc:

Icon
Title
Short description
Optional indicator

Action Card có thể dùng màu pastel dominant. Hình khối ưu tiên chữ nhật rõ cạnh, radius nhẹ và shadow đậm.

13.4 Information Card

Cream / soft white
Black border khi cần
Square / rectangular
Slight radius
Hard shadow rõ

Nội dung lý tưởng:

Label / Icon
Title
1 đoạn hỗ trợ ngắn

Tránh paragraph dài.

13.5 Note Template Card

Dùng cho:

Mặc định

Tối giản

Tự thiết kế

Template mới

Selected state phải có ít nhất 2 tín hiệu và nên làm box nổi bật hơn bằng shadow:

Strong border
+
Check icon
+
Optional accent background

Không chỉ dùng màu để biểu thị selected.

13.6 Pill / Tag

Dùng cho:

category

level

language

streak

trạng thái

filter

Dark Pill

Background: black
Text: cream
Radius: full

Colored Pill

Accent background
Black border
Black text

13.7 Number Badge

Dùng cho:

onboarding

learning process

lesson steps

challenge sequence

Circle
Accent fill
Black border
Bold number

13.8 Input

White / cream background
2px black border
8–10px radius
Rectangular shape
Clear label

Focus:

black border
+
small accent offset shadow / highlight

Error:

coral border/accent
+
clear helper text

Không chỉ đổi màu mà không có text giải thích.

13.9 Progress

Progress phải trực quan và dễ đọc.

Có thể dùng:

████████░░  12 / 15

Hoặc thanh progress Neo‑Brutal:

black outline

flat fill

không gradient

percentage / count rõ

13.10 Achievement / Metric Card

Dùng cho:

streak

số từ đã học

XP

level

completion rate

Cấu trúc:

Large metric
Small label
Optional icon

Ví dụ:

🔥 7
ngày liên tục

14. Icon System

Icon nên:

simple

outline hoặc solid rõ ràng

stroke tương đối dày

ít chi tiết

cùng một icon family

Ưu tiên:

camera

image

pin

palette

book

fire

star

trophy

check

edit

audio

Tránh

glossy 3D icon

icon photorealistic

icon gradient

trộn nhiều pack có stroke khác nhau

icon lớn hơn nội dung mà nó hỗ trợ

15. Memphis Geometry

Memphis chỉ là gia vị.

Có thể sử dụng:

dot pattern

+

×

circle

square

zigzag

outlined shape

mini sticker

Mức sử dụng

Khoảng:

1–3 decorative groups / screen

Có thể tăng nhẹ ở:

onboarding

empty state

celebration

achievement

marketing surface

Giảm mạnh ở:

form

settings

payment

permission

dense learning screens

Decoration phải giúp cân bố cục, không được rải ngẫu nhiên.

16. Background Texture

Có thể dùng dot-grid rất nhẹ.

Opacity: 5–10%
Spacing: 16–24px

Chỉ dùng khi background quá trống.

Không để pattern làm giảm readability.

17. Illustration & Mascot

Mascot / illustration nên:

flat hoặc sticker-like

silhouette rõ

đơn giản

màu thống nhất với palette

friendly

dễ nhận diện ở kích thước nhỏ

Dùng mascot khi

onboarding

celebration

empty state

learning encouragement

daily goal

feature introduction

Không dùng mascot để

lấp khoảng trống vô nghĩa

xuất hiện ở mọi card

thay thế icon chức năng

cạnh tranh với nội dung chính

18. Motion & Interaction

Motion mang cảm giác:

snap · pop · small bounce

Timing:

100–250ms

Phù hợp:

button press

card select

check pop

XP increment

progress update

sticker bounce nhẹ

modal entrance

swipe transition

Tránh

animation dài

elastic quá mạnh

floating liên tục

luxury easing quá mềm

glow animation

Motion phải phản hồi hành động, không chỉ để trang trí.

19. Modern EdTech Layer

EdTech 10% nằm chủ yếu ở trải nghiệm, không phải chỉ màu sắc.

Các pattern phù hợp:

Daily Goal

Learning Progress

Streak

XP

Level

Badge

Mini Challenge

Smart Review

Saved Vocabulary

Template

Custom Creator Mode

Achievement feedback

Nguyên tắc:

Learning first. Gamification second.

Gamification phải hỗ trợ thói quen học, không biến app thành game thuần túy.

20. Tone of Voice

Copy nên:

thân thiện

tự tin

ngắn

dễ hiểu

practical

beginner-friendly

Ví dụ tốt:

Quét một bức ảnh.
Học những từ bạn thật sự nhìn thấy.

Bạn còn 3 từ để hoàn thành mục tiêu hôm nay.

Tránh:

Tiến hành khởi tạo quy trình nhận diện từ vựng bằng trí tuệ nhân tạo.

Ưu tiên ngôn ngữ tự nhiên hơn:

Quét ảnh để tìm từ mới.

21. Content Density

UI không được text-heavy.

Card title

2–6 từ

Card description

1–2 dòng

Helper text

Càng ngắn càng tốt nhưng không được làm mất nghĩa.

Nếu content không vừa:

rút gọn wording

chia section

đổi layout

progressive disclosure

đưa detail sang màn hình / bottom sheet khác

Không giảm font xuống quá nhỏ chỉ để nhét nội dung.

22. One Screen = One Main Job

Mapping gợi ý:

Scan screen
→ Quét hoặc tải ảnh

Scan result
→ Hiểu và chọn từ

Vocabulary detail
→ Học 1 từ

Review screen
→ Trả lời / ghi nhớ

Progress screen
→ Xem tiến độ

Template screen
→ Chọn style note

Custom template
→ Tạo style riêng

Không gom quá nhiều job chính vào cùng một màn hình.

23. App-specific Visual Patterns

23.1 Scan Vocabulary Screen

Ưu tiên:

Title
Short guidance

[ CHỤP ẢNH ] [ TẢI ẢNH ]

Template selector

Primary CTA / Next action

Hai action đầu có thể là large colored action cards.

Decoration chỉ nằm ở vùng trống.

23.2 Vocabulary Note

Note nên giống sticker/card có thể nhận diện ngay.

Ví dụ:

APPLE
/ˈæp.əl/

quả táo

Hierarchy:

Word
Pronunciation
Meaning
Optional image/context

Không để quá nhiều metadata trên mặt note chính.

23.3 Template Picker

Template card phải cho thấy personality khác nhau:

Mặc định
Tối giản
Sticker
Notebook
Tự thiết kế

Selected state rõ bằng border + check.

Không làm mỗi template thành một visual language hoàn toàn khác app.

23.4 Learning Progress

Hiển thị trực tiếp:

12 / 15 từ hôm nay

với progress bar hoặc metric card.

Ưu tiên số lớn, label nhỏ.

23.5 Achievement

Ví dụ:

🔥 7 ngày liên tục
⭐ 100 từ đã học
🏆 Level 5

Achievement có thể “ồn” hơn UI bình thường một chút.

24. State Design

Mọi component tương tác quan trọng cần có:

Default
Pressed
Selected
Focused
Disabled
Loading
Success
Error

Neo‑Brutal visual không được làm mất khả năng phân biệt state.

Selected

Không chỉ dựa vào màu.

Disabled

Không chỉ giảm opacity đến mức unreadable.

Loading

Không thay đổi layout gây nhảy màn hình.

Error

Thông báo rõ lý do và cách sửa.

25. Accessibility & Readability

Phong cách mạnh không được đánh đổi usability.

Bắt buộc

text/background đủ tương phản

tap target tối thiểu hợp lý cho mobile

selected state không dựa vào màu duy nhất

body text đủ lớn

decoration không che content

icon quan trọng có label hoặc semantics

không dùng animation quá nhiều ở task lặp lại

Neo‑Brutalism là visual language, không phải lý do để giảm usability.

26. Anti-Corporate Rules

Không dùng:

corporate blue gradient

glassmorphism

blurred shadows

quá nhiều grey

center alignment khắp nơi

generic dashboard card grid

tiny sharp-corner boxes

stock-business aesthetic

default-looking UI kit không chỉnh sửa

Mục tiêu là:

creator-led EdTech, không phải SaaS dashboard doanh nghiệp.

27. Anti-Template Rules

Không tạo UI kiểu:

Title
+
6 dòng text
+
random icon

Thay vào đó:

action → action card

progress → metric/progress component

process → numbered steps

category → color-coded card/tag

comparison → split layout

important phrase → semantic highlight

achievement → metric card

Nội dung quyết định component.

Không chọn component chỉ vì nó “đẹp”.

28. Signature Elements

Hầu hết các màn hình chủ đạo nên có 1–2 signature elements, ví dụ:

black pill label

strong hard-shadow rectangular card

semantic keyword highlight

number circle

pastel module card

Neo‑Brutal CTA

Không cần đặt tất cả signature vào cùng một màn hình.

29. Design Failure Conditions

Một màn hình bị coi là lệch style nếu:

dùng gradient làm visual chính

dùng soft blurred shadow

dùng nhiều font không liên quan

body text quá nhỏ

mọi thứ đều center

quá nhiều decoration

quá nhiều màu cùng lúc

border/radius không nhất quán

card/button bị bo quá tròn, mất chất boxy

UI quá corporate

hierarchy yếu

layout quá chật

Memphis shape xuất hiện vô nghĩa

mọi component đều có shadow lớn như nhau; shadow phải có hierarchy

selected state khó nhận ra

visual “ồn” hơn nội dung học

30. Screen Design Workflow

Mỗi khi thiết kế màn hình mới:

Step 1 — Xác định job chính

Ví dụ:

Scan
Select
Learn
Review
Create
Track

Step 2 — Chọn focal point

Đâu là thứ user phải nhìn thấy đầu tiên?

Step 3 — Chọn dominant color

Chỉ 1 màu accent chính.

Step 4 — Chọn component theo semantics

Card / CTA / metric / row / template / progress.

Step 5 — Áp tokens

typography

color

border

radius

shadow

spacing

Step 6 — Kiểm tra hierarchy

Có biết ngay nên làm gì tiếp theo không?

Step 7 — Giảm density

Bỏ hoặc đẩy detail không cần thiết sang tầng sau.

Step 8 — Thêm Memphis decoration cuối cùng

Chỉ thêm nếu bố cục thật sự cần.

Step 9 — Kiểm tra interaction states

Selected / pressed / loading / error.

Step 10 — Kiểm tra consistency

So với các màn hình hiện có.

31. Quality Checklist

Trước khi chốt một màn hình:

Có 1 mục tiêu chính rõ ràng?

Có 1 focal point rõ?

Primary CTA nổi bật nhất?

Typography hierarchy rõ?

Phần lớn text được căn trái?

Có đủ whitespace?

Màu dominant rõ?

Không dùng gradient?

Không dùng blurred shadow?

Border/radius nhất quán?

Shadow chỉ xuất hiện ở component cần nhấn?

Selected state có hơn 1 tín hiệu?

Memphis decoration có mục đích?

UI có đang quá nhiều màu?

Body text có dễ đọc?

Icon có đồng nhất?

UI có cảm giác EdTech chứ không phải game?

UI có cảm giác creator-led chứ không corporate?

Có ít nhất 1 signature NeoBrutal element ở màn hình quan trọng?

Visual có hỗ trợ nhiệm vụ thay vì cạnh tranh với nhiệm vụ?

32. Quick Design Prompt

Dùng khi giao cho AI/UI agent:

Modern playful Neo‑Brutalist EdTech mobile interface with Swiss editorial grid, bold sans-serif typography, thick black outlines, hard bottom-right offset shadows, cream and saturated pastel palette, square and rectangular modular cards with only slight corner rounding, pronounced hard bottom-right box shadows, semantic rectangular keyword highlights, restrained Memphis geometric accents, strong alignment, generous negative space, flat colors, high contrast, friendly educational tone, creator-led personality, and clear mobile interaction hierarchy. Avoid gradients, glassmorphism, blurred shadows, generic SaaS dashboard aesthetics, excessive decoration, and visual clutter.

33. Final Design Rule

Phong cách không được hiểu là:

“viền đen + màu sặc sỡ + shadow lớn”.

Định nghĩa đúng là:

Một hệ thống EdTech có cấu trúc Swiss rõ ràng, sử dụng các khối vuông/chữ nhật bo nhẹ và hard box-shadow nổi rõ làm ngôn ngữ Neo‑Brutal chủ đạo, thêm Memphis vừa đủ để có personality, và dùng Modern EdTech patterns để tạo trải nghiệm học tập dễ hiểu, vui và có động lực.

Tỷ lệ cuối cùng

Neo‑Brutalism              55% → Personality
Swiss / International      25% → Structure
Memphis                    10% → Playfulness
Modern EdTech              10% → Learning Experience

Design mantra

Chỉ những thứ quan trọng mới được phép “ồn”.

## Bố cục web (24/12/2026)

- Từ 1024 px: menu dọc bên trái, mỗi chức năng một hàng, Cài đặt nằm dưới cùng. Dưới 1024 px: thanh điều hướng dưới. Mã: `lib/shared/navigation/side_nav_bar.dart`.
- Nội dung là một cột căn giữa, rộng tối đa 1200 px, cuộn từ trên xuống. Không chia trang thành hai cột.
- Nút chat cạnh menu to 88 px, cố định cách góc dưới bên phải 28 px, không tự ẩn và không kéo được; hộp chat mở ngay tại góc đó. Dưới 1024 px nút vẫn 64 px, kéo được và tự nép vào mép.
- Nhiệm vụ, Đấu trường, Thông báo, Cài đặt và Nhóm mở thành hộp nổi khi cửa sổ từ 600×480; nhỏ hơn thì toàn màn hình. Mã: `lib/shared/navigation/popup_box.dart`.
- Nút, thẻ, ô nhập, hộp thoại lấy viền mực và bóng cứng từ `AppTheme.light` và `InkShape`. Đừng đặt `shape`/`side` riêng trong `styleFrom`, trừ khi nút nằm trong khung đã có bóng.

## Nhân vật Deery (24/12/2026)

- App không còn dùng video. Deery là hình vẽ bằng code (`paintPet` với `pet_deery`), nên nét ở mọi kích thước và giống thú cưng trong Cửa hàng.
- Màn hình đăng nhập: `DeeryWorldPicture` trong `lib/shared/widgets/deery_pictures.dart`, tự đổi bố cục theo khung ngang hay dọc.
- Thiết lập ban đầu: `DeeryNoteTaker`. Mỗi bước một cảnh và trang phục. Deery viết khi câu trả lời thay đổi, ngừng sau 1,1 giây rồi cười. Khi máy bật giảm chuyển động, tranh đứng yên nhưng trang giấy vẫn thêm chữ.

## Cửa hàng, ngôn ngữ và ảnh (24/12/2026)

- Cửa hàng chia mỗi mục thành kệ theo bậc, từ Thường đến Huyền thoại, trong kệ xếp rẻ trước; quà hành trình ở cuối. Tiêu đề kệ có màu bậc, số sao và "Đã có x/y". Mã: `TierTitle` trong `shop_shelves.dart`.
- Bộ sưu tập xếp một cột trên điện thoại, tối đa ba cột trên màn rộng.
- Bản đồ và bối cảnh xu hướng ghép từ một kho đạo cụ chung trong `map_props.dart` (quán, tháp, đèn neon, đồ ăn, cây, xe). Cảnh mới chỉ cần danh sách đạo cụ và vị trí trong `map_scenes_trend.dart` hoặc `background_art_trend.dart`; đạo cụ không đè lên bảy chặng của bản đồ.
- Mọi danh sách chọn (ngôn ngữ, trình độ, chủ đề bài tập, album trong chat) dùng `InkSelectField` / `showInkPicker` trong `lib/shared/widgets/ink_select.dart`: ô viền mực có cờ, danh sách nổi cuộn được, chỉ dòng đang chọn có viền, nền vàng nhạt và dấu tích, các dòng khác không viền, có thể kèm icon; mỗi dòng cao từ 52 px. Màu chữ đặt cố định theo nền, không lấy từ theme. Đừng dùng `DropdownButton`.
- Chọn ngôn ngữ muốn học và trình độ ở bước 2 của thiết lập ban đầu và trong Cài đặt. Chọn giao diện chỉ có Tiếng Việt và English.
- Đầu trang Album có một nhãn trạng thái: Đang đồng bộ, Đã đồng bộ hoặc Offline. Kéo xuống để đồng bộ ngay. Thẻ hỏi bật đồng bộ chỉ hiện khi tài khoản chưa trả lời.
- Cài đặt → Ảnh trên máy: số ảnh, dung lượng và nút dọn. Luôn hỏi lại và nói rõ ảnh nào được giữ.
- Nhắc học: app xin quyền một lần ở Trang chủ, lên lịch 14 ngày tới và lên lại mỗi lần mở app. Hôm đã thắp lửa thì không nhắc. Lời nhắc thân thiện, xoay vòng bốn câu, biểu tượng đầu Deery một màu (`ic_stat_deery`). Chưa dùng trên web.

## Góc vui, ảnh chia sẻ và ảnh đại diện (24/12/2026)

- Thẻ "Góc vui" ở Trang chủ gom Flashcard (một ô rộng cả hàng ở trên cùng) và sáu lối vào, 2, 3 hoặc 6 ô một hàng theo bề rộng thẻ và cỡ chữ (`EntryGrid.columnsFor`), để hàng nào cũng đầy. Mã: `home_fun_card.dart`.
- Trên cảnh thú cưng chỉ có ba nút biểu tượng 46 px (tay cầm game, loa, móc áo), có tooltip và nhãn cho trình đọc màn hình, không có chữ để khỏi che nền. Mã: `SceneButton` trong `lib/shared/widgets/scene_button.dart`.
- Thẻ Đấu trường ở Trang chủ có sáu ô trò chơi, rồi một hàng hai ô (Đại chiến lớp, Trận đấu của tôi), chạm cả ô để mở; không có nút "Chơi" riêng.
- Thứ tự Trang chủ: thú cưng và chuỗi ngày, nhiệm vụ hôm nay, bản đồ, Góc vui, Đấu trường. Bảng xếp hạng chỉ có ở trang Bạn bè. Bản đồ hiện ba ngày gần nhất, bấm "Xem cả bản đồ" để mở hết và "Thu gọn bản đồ" để gọn lại; máy nhớ lựa chọn. Ở bản đồ tháng, nút "Đổi bản đồ" nằm giữa hai mũi tên; không đủ chỗ cho chữ thì xuống hàng riêng.
- Chấm trạng thái ở góc ảnh đại diện trong trang Bạn bè: xanh (đang dùng, hoặc vừa rời app chưa quá năm phút), vàng (mở app nhưng năm phút không chạm), xám (offline). Có tooltip và nhãn cho trình đọc màn hình; chưa biết trạng thái thì không hiện chấm. Mã: `friend_presence_dot.dart`.
- Danh sách bạn bè có hai nút xếp thứ tự: "Mới kết bạn" và "Hoạt động gần đây". Trong lớp, giáo viên xếp học viên theo hoạt động hoặc theo tên, lọc người vắng từ 7 ngày và người đang tắt chat; từ 8 học viên thì có ô tìm. Mã: `group_members_section.dart`.
- Chọn người để thêm vào lớp hay nhóm chat đều dùng `showFriendPicker`: chỉ hiện bạn bè chưa ở trong đó, ghi rõ khi hết chỗ.
- Trong lớp, ba việc giáo viên làm nhiều nhất (thêm học viên, giao bài tập, báo cho cả lớp) là nút ở đầu trang. Xóa lớp hoặc nhóm chat dùng `confirmGroupDeletion`: phải đánh dấu "Tôi hiểu là không khôi phục được" thì nút xóa mới bấm được.
- Trong chat của lớp, thông báo và bài tập là thẻ vàng rộng cả hàng nằm giữa các tin, đúng lúc giáo viên gửi (`class_notice_card.dart`). Thanh ghim ở đầu chat cũng nền vàng: thu gọn hiện mục mới nhất và số mục, mở ra thấy tất cả (`photo_homework_banner.dart`).
- Giữ một tin để mở bảng việc: ghim hoặc bỏ ghim, và "Lưu vào album" với ảnh người khác gửi. Tin chữ không lưu được. Ảnh lưu từ chat không gửi lại được. Mã: `chat_message_actions.dart`.
- Quét ảnh chỉ có ở nút tròn cam của thanh dưới (trên máy tính: menu bên trái), Trang chủ không lặp lại. Flashcard là ô đầu tiên của Góc vui, rộng cả hàng, để không gì chen giữa thú cưng, nhiệm vụ và bản đồ. Lớp học nằm ở trang Bạn bè, trên máy tính là menu bên trái; Trang chủ không lặp lại. Khi có menu bên trái thì Trang chủ cũng không lặp lại chuông và cài đặt. Các lối vào khác dùng `EntryTile`: một cảnh nhỏ có Deery, bạn bè hoặc đồ vật ở trên, tên ở dưới, không chú thích. Mọi ô trong một thẻ chung một nền nhạt (Góc vui vàng nhạt, Đấu trường xanh nhạt); tranh phân biệt các ô, không tô mỗi ô một màu nền. Cảnh vẽ trong `lib/shared/widgets/entry_pictures.dart`, chỉ dùng vàng, san hô, bạc hà, xanh trời và trắng.
- Nút "Thắp lửa" xanh khi hôm nay chưa tính vào chuỗi; đã tính thì xám, không bấm được và ghi "Đã thắp hôm nay". Quy tắc: `docs/daily_flame_checkin.md`.
- Ảnh chia sẻ có khung 360×640 và xuất ra 1080×1920. Luôn bọc trong `SharePicture` để ảnh giống nhau trên mọi màn hình, không phụ thuộc cỡ chữ của máy. Không ảnh nào tự đăng: người dùng phải bấm Chia sẻ. Mã: `lib/shared/share/`.
- Nút quay lại ở mọi trang là `AppBackButton`: mũi tên trơn, trong hộp nổi thì là dấu X. Không vẽ kiểu riêng.
- Nút bấm được tối thiểu 44 px, kể cả trên web (`AppTheme` đặt `MaterialTapTargetSize.padded`).
- Thanh dưới trên điện thoại có tên dưới mỗi nút.
- Web có bản mới thì tab tự nạp lại lúc không ai bị phiền; ở yên một trang chính thì hiện thanh nhỏ "Có bản mới · Cập nhật" phía trên thanh dưới (`web_update_bar.dart`). Không hiện khi có trang hoặc hộp thoại ở trên. Quy tắc: `deploy/cloudflare/README.md`.
- Bong bóng chat chỉ có ở Trang chủ và Bạn bè. Cuộn trang thì nó nép vào mép. Trên máy tính nó nằm ở mép phải, hiện ra khi rê chuột tới hoặc khi có tin chưa đọc.
- Từ dùng: "Lớp" cho lớp học và Đại chiến lớp, "nhóm" chỉ cho nhóm chat của bạn bè, "Thẻ ảnh" cho thẻ chia sẻ, "Flashcard" cho thẻ học.
- Bản đồ: ngày chưa tới có khóa xám nhạt, hôm nay chưa có ảnh thì hiện biểu tượng chụp ảnh, ngày có ảnh màu xanh lá.
- Trang mở thành hộp nổi dùng `PopupPage`: nút đóng, tiêu đề, một cột cuộn rộng tối đa 560 px. Trên điện thoại trang chiếm toàn màn hình.
- Việc không hoàn tác được phải hỏi lại bằng `confirmDialog`. Nút xác nhận ghi rõ hành động; đặt `destructive: true` khi có thứ bị xoá.
- Ảnh đại diện thú cưng vẽ bằng `PetAvatarPainter`: mặt thú cưng trên nền phấn. Mọi nơi hiện người dùng đều dùng `AppUserAvatar`, không tự vẽ vòng tròn riêng. Người dùng chỉ chọn được thú cưng đã có và avatar đã nhận; món chưa có hiện ổ khóa cùng cách lấy. 12 avatar `avt_*` có cảnh nền riêng, bậc Sử thi và Huyền thoại có khung màu.
- Độ khó của chặng hành trình luôn hiện bằng 1–4 ngọn lửa kèm chữ, không chỉ bằng màu.
- Thẻ bấm được phải có nhãn nút cho trình đọc màn hình (`Semantics(button: true)` khi dùng `InkWell`).

## Đấu trường: hai người đấu cùng lúc (25/12/2026)

- Người mời vào thẳng phòng chờ: hai thú cưng (thú cưng của bạn mờ đi khi chưa vào phòng), đồng hồ của lời mời, thông tin trận và nút "Hủy lời mời". Đủ hai người thì đếm ngược rồi vào câu đầu. Mã: `arena_duel_view.dart`.
- Lời mời là thẻ giữa màn hình, trên mọi trang, nền phía sau tối và không bấm được; chỉ có "Vào đấu" và "Từ chối". Lời mời không nằm trong Thông báo. Mã: `arena_invite_host.dart`.
- Điểm của hai người nằm cạnh tên trên sân khấu. Dưới sân khấu là một dòng trạng thái ("Đang chờ … trả lời…", "… đã trả lời!", "Mất kết nối, đang thử lại…"). Dòng này luôn chiếm chỗ để câu hỏi và nút trả lời không bị xê dịch.
- Kết quả từng câu của bạn chỉ hiện khi câu đã đóng cho cả hai.
- Hết trận, thú cưng thắng vui, thú cưng thua buồn. Tám biểu cảm cố định (`ArenaEmote`), không gõ chữ được; biểu cảm hiện trong bong bóng trên thú cưng của người gửi và bật lại mỗi lần gửi.
- Rời trận đang đấu phải hỏi lại và nói rõ ai thắng. Đồng hồ đếm bằng `SecondsLeft` hoặc `CountdownBar`, theo thời gian máy chủ báo, và vẫn chạy khi máy giảm chuyển động.

## Camera và nhãn trên ảnh (24/12/2026)

- Camera trên web mở bằng camera sau; nút đổi camera nằm cạnh nút chụp. Khung ngắm là một tấm ảnh in viền mực trên nền giấy kẻ, nút chụp màu vàng. Mã: `camera_capture_view.dart`. App Android vẫn dùng camera của máy.
- Ảnh đã quét chỉ có mũi tên và nhãn từ. Không vẽ khung hay nền quanh vật thể, cả trong mẫu nhãn tự thiết kế.

## Chuyển động và độ mượt trên web (24/12/2026)

- Trang trí lặp mãi (lửa, thú cưng, rương, pháo hoa) dùng `AmbientMotion`, không tự tạo `AnimationController.repeat()`. Mọi trang trí chạy chung một nhịp 20 hình/giây trên web, 30 trên app; đứng yên khi giảm chuyển động, khi bị trang khác che, khi ra khỏi màn hình và khi đang cuộn.
- Hình vẽ nhiều nét mà đứng yên thì bọc `StillPicture`; `subject` phải kể đủ mọi thứ làm hình thay đổi. Thẻ lớn trong trang cuộn thì bọc `ScrollPicture`.
- Mã và lý do: `lib/shared/motion/`.

## Âm thanh của cảnh (25/12/2026)

- Mỗi bối cảnh và bản đồ có một đoạn âm thanh lặp. Mặc định tắt. Bật bằng nút loa trên cảnh thú cưng, trên bản đồ học tập và trên sân khấu của Cửa hàng; nhãn đọc màn hình là "Bật âm thanh" hoặc "Tắt âm thanh".
- Mỗi lúc chỉ một âm thanh, chỉ khi đang xem Trang chủ hoặc Cửa hàng. Không báo lỗi khi không phát được: âm thanh chỉ là trang trí.
- Trong Cửa hàng, món có âm thanh ghi "Có âm thanh" dưới mô tả và nghe thử được trước khi mua.
- Cách hoạt động và cách thêm âm thanh: `docs/scene_sounds.md`.

## Trang quản trị (24/12/2026)

- Giao diện riêng, trầm hơn app: nền kem nhạt, thẻ trắng viền mảnh, thanh bên màu mực. Màu chỉ dành cho số liệu và việc đang chờ. Mã: `lib/features/admin/presentation/widgets/`.
- Biểu đồ dùng `DayChart` (theo ngày) và `RankBars` (xếp hạng), một trục duy nhất. Màu theo thứ tự cố định: xanh dương, cam; đỏ chỉ cho lỗi. Mỗi biểu đồ theo ngày xem được dạng bảng.
- Trạng thái luôn có biểu tượng và chữ (`StateLabel`), không chỉ bằng màu.
- Bảng từ 620 px là hàng và cột; hẹp hơn thì mỗi dòng thành một khối (`AdminTable`).
