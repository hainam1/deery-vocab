part of 'accessory_art.dart';

/// Where each accessory sits when drawn by [paintAccessoryIcon], so a shop tile
/// can centre it. `pet_art_test.dart` compares these with the real pixels.
const accessoryFrames = <String, Rect>{
  'acc_straw_hat': Rect.fromLTRB(38, 0, 162, 65),
  'acc_party_hat': Rect.fromLTRB(72, -14, 128, 58),
  'acc_flower': Rect.fromLTRB(44, 32, 157, 71),
  'acc_grad_cap': Rect.fromLTRB(36, 4, 164, 71),
  'acc_crown': Rect.fromLTRB(51, -3, 149, 61),
  'acc_sprout': Rect.fromLTRB(68, 0, 140, 54),
  'acc_beanie': Rect.fromLTRB(44, -13, 156, 65),
  'acc_chef': Rect.fromLTRB(51, -16, 149, 63),
  'acc_headphones': Rect.fromLTRB(28, 26, 172, 107),
  'acc_pirate': Rect.fromLTRB(32, 2, 168, 63),
  'acc_wizard': Rect.fromLTRB(32, -12, 168, 70),
  'acc_halo': Rect.fromLTRB(54, -3, 146, 35),
  'acc_round_glasses': Rect.fromLTRB(45, 68, 155, 106),
  'acc_sunglasses': Rect.fromLTRB(43, 72, 157, 102),
  'acc_heart_glasses': Rect.fromLTRB(44, 73, 156, 106),
  'acc_goggles': Rect.fromLTRB(36, 19, 176, 111),
  'acc_hero_mask': Rect.fromLTRB(40, 67, 186, 105),
  'acc_monocle': Rect.fromLTRB(101, 65, 151, 138),
  'acc_scarf': Rect.fromLTRB(50, 120, 150, 178),
  'acc_bow_tie': Rect.fromLTRB(68, 122, 132, 154),
  'acc_medal': Rect.fromLTRB(58, 118, 142, 187),
  'acc_bell': Rect.fromLTRB(54, 120, 146, 170),
  'acc_lei': Rect.fromLTRB(48, 116, 152, 162),
  'acc_backpack': Rect.fromLTRB(44, 82, 156, 200),
  'acc_surfboard': Rect.fromLTRB(134, 16, 199, 208),
  'acc_cape': Rect.fromLTRB(24, 122, 186, 208),
  'acc_butterfly_wings': Rect.fromLTRB(24, 92, 176, 195),
  'acc_angel_wings': Rect.fromLTRB(28, 79, 172, 165),
  'acc_ice_cream': Rect.fromLTRB(123, 105, 161, 190),
  'acc_balloon': Rect.fromLTRB(158, 14, 205, 100),
  'acc_book': Rect.fromLTRB(110, 143, 170, 202),
  'acc_boba': Rect.fromLTRB(118, 112, 166, 196),
  'acc_star_lantern': Rect.fromLTRB(129, 71, 209, 192),
  'acc_wand': Rect.fromLTRB(129, 101, 190, 192),
  'acc_compass': Rect.fromLTRB(119, 139, 169, 197),
  'acc_trophy': Rect.fromLTRB(109, 134, 177, 198),
  'acc_bucket_hat': Rect.fromLTRB(32, -7, 168, 66),
  'acc_beret': Rect.fromLTRB(38, -2, 161, 60),
  'acc_cat_ears': Rect.fromLTRB(42, 2, 158, 76),
  'acc_bunny_ears': Rect.fromLTRB(42, -21, 158, 76),
  'acc_frog_hat': Rect.fromLTRB(42, -4, 158, 65),
  'acc_duck_hat': Rect.fromLTRB(42, -15, 158, 76),
  'acc_cowboy': Rect.fromLTRB(20, -12, 180, 65),
  'acc_propeller': Rect.fromLTRB(44, -13, 156, 70),
  'acc_santa': Rect.fromLTRB(42, -1, 176, 65),
  'acc_cake_hat': Rect.fromLTRB(54, -27, 146, 62),
  'acc_ribbon': Rect.fromLTRB(52, 11, 148, 69),
  'acc_quai_thao': Rect.fromLTRB(26, 11, 174, 114),
  'acc_pixel_glasses': Rect.fromLTRB(42, 77, 159, 100),
  'acc_star_glasses': Rect.fromLTRB(44, 61, 156, 110),
  'acc_cinema_glasses': Rect.fromLTRB(44, 72, 156, 104),
  'acc_cucumber': Rect.fromLTRB(60, 69, 140, 103),
  'acc_stickers': Rect.fromLTRB(44, 79, 156, 113),
  'acc_pearls': Rect.fromLTRB(52, 120, 148, 176),
  'acc_bandana': Rect.fromLTRB(54, 122, 146, 181),
  'acc_camera': Rect.fromLTRB(57, 119, 143, 187),
  'acc_cloud_pillow': Rect.fromLTRB(36, 116, 164, 166),
  'acc_peach_lei': Rect.fromLTRB(47, 118, 153, 157),
  'acc_guitar': Rect.fromLTRB(71, 21, 192, 184),
  'acc_jetpack': Rect.fromLTRB(32, 103, 168, 201),
  'acc_dragon_wings': Rect.fromLTRB(31, 74, 169, 174),
  'acc_teddy_pack': Rect.fromLTRB(118, 90, 191, 196),
  'acc_rainbow': Rect.fromLTRB(-5, 53, 205, 173),
  'acc_lightstick': Rect.fromLTRB(117, 95, 171, 190),
  'acc_phone': Rect.fromLTRB(128, 84, 180, 188),
  'acc_banh_mi': Rect.fromLTRB(101, 122, 180, 189),
  'acc_lollipop': Rect.fromLTRB(120, 100, 172, 194),
  'acc_bouquet': Rect.fromLTRB(115, 94, 178, 194),
  'acc_mic': Rect.fromLTRB(126, 107, 171, 192),
  'acc_gamepad': Rect.fromLTRB(101, 144, 185, 194),
  'acc_matcha': Rect.fromLTRB(115, 102, 171, 197),
  'acc_skewer': Rect.fromLTRB(129, 89, 175, 200),
};

/// One accessory without a pet. Things a pet's body normally hides are filled
/// in: wings move together and the backpack turns its front to the viewer.
void paintAccessoryIcon(InkCanvas ink, String id) {
  const pose = PetPose(time: .6);
  switch (id) {
    case 'acc_backpack':
      _backpackFront(ink);
    case 'acc_butterfly_wings' || 'acc_angel_wings' || 'acc_dragon_wings':
      for (final side in _sides) {
        ink.canvas
          ..save()
          ..translate(-24 * side, 0)
          ..clipRect(Rect.fromLTWH(side < 0 ? -100 : 100, 0, 200, 220));
        paintAccessory(ink, id, pose);
        ink.canvas.restore();
      }
    case 'acc_balloon':
      // The full string would leave the balloon itself tiny.
      ink.canvas
        ..save()
        ..clipRect(const Rect.fromLTRB(120, 0, 220, 100));
      paintAccessory(ink, id, pose);
      ink.canvas.restore();
    default:
      paintAccessory(ink, id, pose);
      paintBackStraps(ink, id);
  }
}

void _backpackFront(InkCanvas ink) {
  const blue = Color(0xFF3F92E0);
  const deep = Color(0xFF2F78C4);
  ink
    ..limb(
      Path()
        ..moveTo(86, 98)
        ..quadraticBezierTo(86, 87, 100, 87)
        ..quadraticBezierTo(114, 87, 114, 98),
      5,
      deep,
    )
    ..box(const Rect.fromLTWH(46, 142, 20, 44), 9, deep)
    ..box(const Rect.fromLTWH(134, 142, 20, 44), 9, deep)
    ..box(const Rect.fromLTWH(56, 96, 88, 102), 26, blue)
    ..box(const Rect.fromLTWH(68, 152, 64, 36), 10, deep)
    ..line(
      Path()
        ..moveTo(76, 163)
        ..lineTo(124, 163),
      width: 3,
    )
    ..line(
      Path()
        ..moveTo(57, 130)
        ..quadraticBezierTo(100, 146, 143, 130),
    )
    ..box(const Rect.fromLTWH(93, 128, 14, 18), 5, _gold);
}
