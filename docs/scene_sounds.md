# Âm thanh của bối cảnh và bản đồ

Mỗi bối cảnh (`bg_*`) và bản đồ (`map_*`) có một đoạn âm thanh lặp. Vài cảnh giống nhau dùng chung một đoạn. Âm thanh đi kèm cảnh, không bán riêng và không đổi gì trong cơ sở dữ liệu.

## Người dùng thấy gì

- Mặc định tắt. Nút loa của cảnh thú cưng nằm cạnh chuông thông báo ở đầu Trang chủ. Bản đồ học tập và sân khấu Cửa hàng có nút loa riêng.
- Khi bật, âm lượng phát của bối cảnh và bản đồ tăng dần đến mức 25% trên cả web và điện thoại.
- Mỗi lúc chỉ một âm thanh. Ở Trang chủ, bật loa của cảnh thú cưng thì loa của bản đồ tắt, và ngược lại.
- Ở Cửa hàng, âm thanh theo cảnh đang hiện trên sân khấu, kể cả món chỉ đang thử. Bật ở đây thì máy nhớ "bối cảnh" hoặc "bản đồ" tùy cảnh đang hiện.
- Lựa chọn được nhớ trên từng máy (`SharedPreferences`, khóa `scene_sound_choice`: `off`, `background`, `map`), không theo tài khoản.
- Âm thanh dừng khi sang trang khác, khi có trang, hộp nổi, bảng kéo hoặc menu mở phía trên, khi đăng xuất, và khi app hoặc tab bị ẩn. Trở lại thì tự phát tiếp. Hộp hỏi nhỏ như xác nhận mua không làm dừng.
- Trình duyệt chỉ cho phát sau một lần chạm. Mở lại web khi đang bật thì âm thanh bắt đầu ở lần chạm đầu tiên. Không phát được thì im lặng, không báo lỗi.

## Mã

Tất cả ở `lib/features/scene_sound/`:

- `scene_sounds.dart`: cảnh nào dùng đoạn nào (`sceneSounds`) và độ dài vòng lặp của từng đoạn (`sceneClipPeriods`).
- `scene_sound_controller.dart`: quyết định đoạn nào được nghe, từ lựa chọn đã nhớ, các cảnh đang thấy được và trạng thái của app.
- `scene_sound_button.dart`: nút loa. Nút cũng báo cho bộ điều khiển biết cảnh của nó có đang hiện không. Khi bật tắt chỉ nút vẽ lại, cảnh thì không.
- `player/`: phát trên web bằng Web Audio, trên điện thoại bằng `audioplayers`.

Để không làm chậm app:

- Khi tắt, app không tải tệp nào và không tạo trình phát.
- Chỉ tải đoạn đang cần và chỉ giữ một đoạn đã giải mã.
- Đổi cảnh thì chờ 400 ms mới tải, nên lướt nhanh trong Cửa hàng không tải hết mọi đoạn. Câu trả lời đến muộn bị bỏ.
- Không có gì chạy theo từng khung hình.

Trên điện thoại, âm thanh trộn với nhạc của app khác, không giành loa, và trên iPhone theo công tắc im lặng. iPhone chỉ có một thiết lập âm thanh cho cả app, nên khi dừng, trình phát trả lại thiết lập thường cho phần đọc từ.

Hiện không từ nào được đọc thành tiếng ở Trang chủ hay Cửa hàng, nên không có phần tạm dừng riêng cho việc đó. Nếu sau này có nút đọc từ ở hai trang này, bộ điều khiển phải im trong lúc đọc.

## Tệp âm thanh

`assets/sounds/<tên>.mp3`, 44,1 kHz, mono, 64 kbit/s, tối đa 260 kB.

MP3 luôn có thêm một chút im lặng ở hai đầu do bộ mã hóa, và mỗi trình duyệt cắt phần đó một kiểu. Vì vậy tệp dài hơn vòng lặp:

```
[0,25 giây cuối của vòng] [vòng lặp dài L giây] [0,25 giây đầu của vòng]
```

Trình duyệt lặp từ 0,25 đến 0,25 + L. L phải là số đúng ghi trong `sceneClipPeriods`, không lấy từ độ dài tệp. L sai thì nghe thấy tiếng vấp mỗi vòng.

Trên điện thoại `audioplayers` lặp cả tệp, nên 0,5 giây ở chỗ nối được phát hai lần. Cần nghe thử trên máy thật trước khi phát hành app.

## Thêm một âm thanh

1. Làm tệp đúng định dạng trên, đặt vào `assets/sounds/`. Chỉ dùng nguồn CC0 hoặc thuộc phạm vi công cộng.
2. Thêm độ dài vòng lặp vào `sceneClipPeriods`.
3. Thêm mã cảnh vào `sceneSounds`. Cảnh mới trong Cửa hàng cũng phải có dòng ở đây.
4. Ghi nguồn vào phần dưới.
5. Chạy `flutter test test/features/scene_sound`. Test báo khi một cảnh thiếu âm thanh, thiếu tệp hoặc thiếu độ dài.

## Nguồn và giấy phép

Các bản thu Freesound trong bảng đều mang giấy phép [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). Mỗi liên kết trỏ đến trang của tác giả. Các nhạc cụ còn lại do script của dự án tổng hợp.

| Đoạn | Vòng (giây) | Dung lượng (byte) | Bản thu và tác giả | Nghiệm thu file |
|---|---:|---:|---|---|
| meadow | 22 | 180349 | [summer meadow with wind by Garuda1982](https://freesound.org/people/Garuda1982/sounds/639459/) · [Summer Meadow by baryy](https://freesound.org/people/baryy/sounds/409143/) · [robin song by Andrew.soundscape](https://freesound.org/people/Andrew.soundscape/sounds/671058/) | OK |
| forest | 22 | 180349 | [forest birds.wav by Desmond178](https://freesound.org/people/Desmond178/sounds/581727/) · [ducks at the lake.wav by monotraum](https://freesound.org/people/monotraum/sounds/536487/) · [Birds singing at stream by enhuber](https://freesound.org/people/enhuber/sounds/517913/) | OK |
| night_forest | 22 | 180349 | [Crickets chirping in the Night at the Forest 001 by Borgory](https://freesound.org/people/Borgory/sounds/751465/) · [Crickets At Night - Raw sound by Defelozedd94](https://freesound.org/people/Defelozedd94/sounds/522299/) · [Birds singing at stream by enhuber](https://freesound.org/people/enhuber/sounds/517913/) | OK |
| autumn | 22 | 180349 | [Autumn wind and dry leaves.wav by Stek59](https://freesound.org/people/Stek59/sounds/457318/) · [GAVDOS_Dry_Wind_Pine_Trees_ORTF by nicotep](https://freesound.org/people/nicotep/sounds/843928/) · [Footsteps on dry leaves by eqavox](https://freesound.org/people/eqavox/sounds/683958/) | OK |
| waves | 22 | 180349 | [Ocean waves with gulls by pymander](https://freesound.org/people/pymander/sounds/535091/) · [Gentle ocean waves birdsong and gull.WAV by jackmichaelking](https://freesound.org/people/jackmichaelking/sounds/518637/) · [Seagulls distant.wav by Ambientsoundapp](https://freesound.org/people/Ambientsoundapp/sounds/537854/) | OK |
| underwater | 22 | 180349 | [Underwater Ambience by Fission9](https://freesound.org/people/Fission9/sounds/504641/) · [WATRUndwtr_Underwater Bubble Flow Loop_KOLBYR_FREE SOUNDS by KolbyRFX](https://freesound.org/people/KolbyRFX/sounds/852478/) · [Bubbles In Water by calebrankin](https://freesound.org/people/calebrankin/sounds/529383/) | OK |
| bay | 22 | 180349 | [Venise_small_Boat_Lapping_water by nicotep](https://freesound.org/people/nicotep/sounds/843246/) · [waves lap at small boat hull motorboat +distant birds.flac by kyles](https://freesound.org/people/kyles/sounds/637980/) · [Seagulls distant.wav by Ambientsoundapp](https://freesound.org/people/Ambientsoundapp/sounds/537854/) | OK |
| pool | 22 | 180349 | [outdoor pool.wav by bruno.auzet](https://freesound.org/people/bruno.auzet/sounds/529787/) · [dive.wav by bruno.auzet](https://freesound.org/people/bruno.auzet/sounds/529793/) · [Swimming pool outdoor in Romania during the summer by felix.blume](https://freesound.org/people/felix.blume/sounds/238386/) | OK |
| snow | 22 | 180349 | [G55-06-Desolate Wind.wav by craigsmith](https://freesound.org/people/craigsmith/sounds/438860/) · [swirling winter wind gusty grains sand.flac by kyles](https://freesound.org/people/kyles/sounds/454213/) · [2023 leaves snow wind forest_MIXPRE-759.wav by peterkotrha](https://freesound.org/people/peterkotrha/sounds/676801/) | OK |
| rice | 22 | 180349 | [Countryside Ambience Spring by Kinoton](https://freesound.org/people/Kinoton/sounds/514550/) · [Frogs.wav by gtjuks](https://freesound.org/people/gtjuks/sounds/348160/) · [Rice Field by qubodup](https://freesound.org/people/qubodup/sounds/812037/) | OK |
| cafe_rain | 22 | 180349 | [Rain on window by ckjzam](https://freesound.org/people/ckjzam/sounds/457153/) · [Bustling Cafe Ambience by Talitha5](https://freesound.org/people/Talitha5/sounds/509950/) · [TeaCup44.wav by ahill86](https://freesound.org/people/ahill86/sounds/206171/) | OK |
| shop | 22 | 180349 | [Restaurant ambience chatter by mycompasstv](https://freesound.org/people/mycompasstv/sounds/474740/) · [shop_door_bell.wav by 3bagbrew](https://freesound.org/people/3bagbrew/sounds/57743/) · [Ice Cubes Dropped in a Glass.aif by ftpalad](https://freesound.org/people/ftpalad/sounds/119917/) | OK |
| street_food | 22 | 180349 | [Evening food market atmosphere at street side by lastraindrop](https://freesound.org/people/lastraindrop/sounds/755969/) · [Sizzling in a wok by freemaster2](https://freesound.org/people/freemaster2/sounds/402380/) · [frying rice on a wok.wav by soundofsong](https://freesound.org/people/soundofsong/sounds/679946/) | OK |
| library | 22 | 180349 | [room tone medium quiet library carpeted empty with heavy building ambience +distant sounds.flac by kyles](https://freesound.org/people/kyles/sounds/635727/) · [clock_ticking.wav by tackerproductions](https://freesound.org/people/tackerproductions/sounds/517102/) · [Page Turns - 5 by SpaceJoe](https://freesound.org/people/SpaceJoe/sounds/484960/) | OK |
| school | 22 | 180349 | [Children school recess by allholy](https://freesound.org/people/allholy/sounds/702735/) · [School bell.wav by deleted_user_7020630](https://freesound.org/people/deleted_user_7020630/sounds/378394/) · [Drum Hit 2.wav by robertmcdonald](https://freesound.org/people/robertmcdonald/sounds/139506/) | OK |
| train | 22 | 180349 | [train interior ambience 1a by Yoyodaman234](https://freesound.org/people/Yoyodaman234/sounds/341208/) · [Distant Train by flumpytripod](https://freesound.org/people/flumpytripod/sounds/841541/) | OK |
| onsen | 22 | 180349 | [water stream small trickle.flac by kyles](https://freesound.org/people/kyles/sounds/637977/) · [Small Falling Water Onto Stones.wav by lolamadeus](https://freesound.org/people/lolamadeus/sounds/179361/) · [Bamboo Knock.wav by Romeo_Kaleikau](https://freesound.org/people/Romeo_Kaleikau/sounds/588244/) | OK |
| space | 22 | 180349 | [Space Station Drone by db3005](https://freesound.org/people/db3005/sounds/686237/) · [Space ship atmosphere by jmayoff](https://freesound.org/people/jmayoff/sounds/256269/) · [archi_sonar_05.wav by ElanHickler](https://freesound.org/people/ElanHickler/sounds/38704/) | OK |
| sky | 22 | 180349 | [forest light wind through bare trees winter GREAT FOR FALLING SNOW.flac by kyles](https://freesound.org/people/kyles/sounds/637566/) · [Hot air balloon burner by YannSauvin](https://freesound.org/people/YannSauvin/sounds/778358/) · [Windchime soft by Vendarro](https://freesound.org/people/Vendarro/sounds/399538/) | OK |
| desert | 22 | 180349 | [wind light desert day steady eerie with crickets.flac by kyles](https://freesound.org/people/kyles/sounds/454361/) · [Desert wind stereo by KasDonatov](https://freesound.org/people/KasDonatov/sounds/402710/) · [Wind in the Mexican Desert by Sassaby](https://freesound.org/people/Sassaby/sounds/827840/) | OK |
| jungle | 22 | 180349 | [jungle_bird_loop.BOAAY by BOAAY](https://freesound.org/people/BOAAY/sounds/695857/) · [Dense forest 4 Monkeys 2 by fran_marenco](https://freesound.org/people/fran_marenco/sounds/796626/) · [Dinosaur call by Alessandrobraz](https://freesound.org/people/Alessandrobraz/sounds/708641/) | OK |
| city | 22 | 180349 | [Ambience_Berlin_Rooftop.wav by danner](https://freesound.org/people/danner/sounds/426894/) · [Summer Night Ambience – Heat, AC Units, Sparse Traffic by Artem_Zaitsev](https://freesound.org/people/Artem_Zaitsev/sounds/835896/) · [robin song by Andrew.soundscape](https://freesound.org/people/Andrew.soundscape/sounds/671058/) | OK |
| city_rain | 22 | 180349 | [Light rain on street.wav by BonnyOrbit](https://freesound.org/people/BonnyOrbit/sounds/380651/) · [Ambience_Berlin_Rooftop.wav by danner](https://freesound.org/people/danner/sounds/426894/) · [Cars ambience passing R-L on wet road by KikeVilaplana](https://freesound.org/people/KikeVilaplana/sounds/436526/) | OK |
| tet | 30.58 | 248894 | [Lion Dance Drum Rythm - Chinese New Year 2026 by ivolipa](https://freesound.org/people/ivolipa/sounds/846021/) · [applause cheer medium crowd ext close outdoor festival performance.flac by kyles](https://freesound.org/people/kyles/sounds/629852/) · [rope firecracker by j1987](https://freesound.org/people/j1987/sounds/140710/) · [Perc_Large Drum_South Lion Dance Drum 1_Vel 3 by CAT-FOX_ALEX](https://freesound.org/people/CAT-FOX_ALEX/sounds/878071/) · [French gong 2 by Logicogonist](https://freesound.org/people/Logicogonist/sounds/735855/) · [Gong.wav by airtaxi](https://freesound.org/people/airtaxi/sounds/76886/) · [cymbal splash hit nearby chinese opera in park.flac by kyles](https://freesound.org/people/kyles/sounds/452400/) · [FF1.wav by krwoox](https://freesound.org/people/krwoox/sounds/36980/) · [firecrackerrope.wav by j1987](https://freesound.org/people/j1987/sounds/111330/) · [Crowd Cheer by FoolBoyMedia](https://freesound.org/people/FoolBoyMedia/sounds/397434/) | OK |
| xmas | 24 | 196231 | [Sleigh bells 90 bpm loop.wav by soundstack](https://freesound.org/people/soundstack/sounds/255104/) | OK |
| halloween | 24 | 196231 | [Owl Hoot by Breviceps](https://freesound.org/people/Breviceps/sounds/465697/) · [Opening a creaking door by Ryding](https://freesound.org/people/Ryding/sounds/125957/) | OK |
| lantern | 26.4 | 215457 | [gentle river flow by Garuda1982](https://freesound.org/people/Garuda1982/sounds/707576/) · [happy crowd at interval.wav by PitchyWobble](https://freesound.org/people/PitchyWobble/sounds/506719/) | OK |
| zodiac | 24 | 196231 | [Taiko Drumloop 001 (120) by Xinematix](https://freesound.org/people/Xinematix/sounds/491277/) · [French gong 2 by Logicogonist](https://freesound.org/people/Logicogonist/sounds/735855/) · [Rooster Crowing by pooky1](https://freesound.org/people/pooky1/sounds/556913/) · [Horse Galloping.wav by Max_Headroom](https://freesound.org/people/Max_Headroom/sounds/175356/) · [Rooster crow by arelitron](https://freesound.org/people/arelitron/sounds/582624/) · [Horse Gallop - Loopable.mp3 by HebronTheatre](https://freesound.org/people/HebronTheatre/sounds/197212/) | OK |
| concert | 24 | 196231 | [Crowd Cheer by FoolBoyMedia](https://freesound.org/people/FoolBoyMedia/sounds/397434/) · [Crowd Cheering by SoundBiterSFX](https://freesound.org/people/SoundBiterSFX/sounds/730908/) | OK |
| champion | 24 | 196231 | [Crowd Cheer by FoolBoyMedia](https://freesound.org/people/FoolBoyMedia/sounds/397434/) · [Crowd Cheering by SoundBiterSFX](https://freesound.org/people/SoundBiterSFX/sounds/730908/) | OK |
| park | 24 | 196231 | [liseberg amusement park chatter 20170613 by gis_sweden](https://freesound.org/people/gis_sweden/sounds/396439/) · [children1.mp3 by yacou](https://freesound.org/people/yacou/sounds/190894/) | OK |
| arcade | 25.6 | 209188 | Tổng hợp toàn bộ bằng script | OK |
| vapor | 24 | 196231 | Tổng hợp toàn bộ bằng script | OK |
| lofi | 25.6 | 209188 | [Vinyl Crackle 1.wav by scottyhigh20](https://freesound.org/people/scottyhigh20/sounds/493122/) · [Rain on the windows by davidbain](https://freesound.org/people/davidbain/sounds/320473/) | OK |
| candy | 24 | 196231 | Tổng hợp toàn bộ bằng script | OK |
| sakura | 26 | 212323 | [Birds singing at stream by enhuber](https://freesound.org/people/enhuber/sounds/517913/) · [water stream small trickle.flac by kyles](https://freesound.org/people/kyles/sounds/637977/) | OK |

Hai giai điệu thuộc phạm vi công cộng được chơi bằng nhạc cụ tổng hợp. Bản Giáng sinh dùng [The One Horse Open Sleigh, J. L. Pierpont, 1857](https://www.loc.gov/item/2023812429/). Vườn anh đào dùng [Sakura, Collection of Japanese Koto Music, 1888](https://www.flutopedia.com/refs/Izawa_1888_CollectionOfJapaneseKotoMusic_Excerpt_FP.pdf).

### Phần tự tổng hợp trong từng bản phối

| Đoạn | Nhạc cụ và hiệu ứng tổng hợp |
|---|---|
| tet | Đàn dây gảy, sáo, tiếng kèn và bè trầm |
| xmas | Hộp nhạc, chuông, hợp âm rải và bè nền |
| halloween | Celesta, mộc cầm, organ, tiếng gió và tiếng ma |
| lantern | Đàn dây gảy, sáo, chuông và bè trầm |
| zodiac | Đàn dây gảy, sáo, bè trầm và bộ gõ phụ |
| concert | Trống điện tử, bass, hợp âm, giai điệu và hiệu ứng sân khấu |
| champion | Kèn đồng, trống định âm, trống nhỏ và chũm chọe |
| park | Organ vòng quay, chuông, bass và trống |
| arcade | Sóng vuông, hợp âm rải, bass, nhịp và hiệu ứng trò chơi |
| vapor | Synth, piano điện, bass và trống điện tử |
| lofi | Piano điện, đàn dây, bass và trống |
| candy | Hộp nhạc, chuông, đàn dây trầm và bè nền |
| sakura | Koto và sáo shakuhachi |
